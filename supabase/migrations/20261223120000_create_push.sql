-- Bakas: push notifications (PROJECT_PLAN §5.1 "Push", M5; decided Dec 2026).
--
--   * Two kinds, both things people do toward you: someone grooved your
--     photo, someone started following you.
--   * The first groove on a post by a person, and their first follow, tell
--     the other side once; undoing and redoing it doesn't tell them again.
--   * A trigger records the event and calls the `push` Edge Function, which
--     claims it (once) and sends it through Firebase. Nothing here can fail
--     or slow down the groove or the follow itself.
--   * Notifications arrive without sound from 10 PM to 7 AM where the phone
--     is.
--
-- Each project needs its own address once, or nothing is sent:
--   select vault.create_secret('https://<ref>.supabase.co', 'project_url');

create extension if not exists pg_net with schema extensions;

-- ---------------------------------------------------------------------------
-- Phones
-- ---------------------------------------------------------------------------
create table public.push_devices (
  -- The Firebase Installation ID: Bakas on one phone.
  fid                 text primary key
                      check (char_length(fid) between 10 and 200),
  user_id             uuid not null references auth.users (id) on delete cascade,
  -- The app's language on that phone.
  language            text not null check (language in ('en', 'fil')),
  -- Local time minus UTC, for the silent hours.
  utc_offset_minutes  integer not null
                      check (utc_offset_minutes between -720 and 840),
  updated_at          timestamptz not null default now()
);

create index push_devices_user on public.push_devices (user_id);

comment on table public.push_devices is
  'Phones that turned on "Friends'' activity". Only reached through '
  'register_push_device and remove_push_device.';

alter table public.push_devices enable row level security;
revoke all on public.push_devices from anon, authenticated;

-- Puts the caller's phone on the list, or updates it. A phone belongs to
-- whoever signed in on it last.
create function public.register_push_device(
  device_fid text,
  device_language text,
  device_utc_offset_minutes integer
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;

  insert into public.push_devices as d
    (fid, user_id, language, utc_offset_minutes)
  values
    (device_fid, me, device_language, device_utc_offset_minutes)
  on conflict (fid) do update
    set user_id = excluded.user_id,
        language = excluded.language,
        utc_offset_minutes = excluded.utc_offset_minutes,
        updated_at = now();
end;
$$;

-- Takes the caller's phone off the list.
create function public.remove_push_device(device_fid text)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.push_devices
   where fid = device_fid and user_id = (select auth.uid());
$$;

revoke execute on function
  public.register_push_device(text, text, integer),
  public.remove_push_device(text)
  from public, anon;
grant execute on function
  public.register_push_device(text, text, integer),
  public.remove_push_device(text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------
create table private.push_events (
  -- Random, and known only to the call that sends the event.
  id            uuid primary key default gen_random_uuid(),
  kind          text not null check (kind in ('groove', 'follow')),
  recipient_id  uuid not null references auth.users (id) on delete cascade,
  actor_id      uuid not null references auth.users (id) on delete cascade,
  -- The grooved post; null for a follow.
  post_id       uuid references public.posts (id) on delete cascade,
  created_at    timestamptz not null default now(),
  -- When the Edge Function took it, so it goes out once.
  claimed_at    timestamptz,
  check ((kind = 'groove') = (post_id is not null)),
  unique nulls not distinct (kind, recipient_id, actor_id, post_id)
);

create index push_events_recipient on private.push_events (recipient_id);
create index push_events_actor on private.push_events (actor_id);
create index push_events_post on private.push_events (post_id);

comment on table private.push_events is
  'What people were, or would have been, notified about; once per person '
  'and post.';

alter table private.push_events enable row level security;
revoke all on private.push_events from public, anon, authenticated;

-- Records an event and asks the Edge Function to send it, unless it was
-- recorded before or the recipient has no phone on the list.
create function private.push(
  event_kind text,
  recipient uuid,
  actor uuid,
  post uuid default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  event uuid;
  base_url text;
begin
  if recipient = actor or private.blocked_between(recipient, actor) then
    return;
  end if;

  insert into private.push_events (kind, recipient_id, actor_id, post_id)
  values (event_kind, recipient, actor, post)
  on conflict do nothing
  returning id into event;

  if event is null or not exists (
    select 1 from public.push_devices where user_id = recipient
  ) then
    return;
  end if;

  select decrypted_secret into base_url
    from vault.decrypted_secrets
   where name = 'project_url';
  if base_url is null then
    return;
  end if;

  -- Queued; sent after this transaction commits.
  perform net.http_post(
    url := base_url || '/functions/v1/push',
    body := jsonb_build_object('event', event)
  );
exception when others then
  -- A notification is an extra: the groove or follow still goes through.
  raise warning 'push failed: %', sqlerrm;
end;
$$;

revoke execute on function private.push(text, uuid, uuid, uuid)
  from public, anon, authenticated;

create function private.push_on_groove()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.push('groove', p.user_id, new.user_id, p.id)
     from public.posts p
    where p.id = new.post_id and p.hidden_at is null;
  return null;
end;
$$;

create function private.push_on_follow()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.push('follow', new.followee_id, new.follower_id);
  return null;
end;
$$;

revoke execute on function private.push_on_groove(), private.push_on_follow()
  from public, anon, authenticated;

create trigger push_on_groove
  after insert on public.grooves
  for each row execute function private.push_on_groove();

create trigger push_on_follow
  after insert on public.follows
  for each row execute function private.push_on_follow();

-- ---------------------------------------------------------------------------
-- For the Edge Function
-- ---------------------------------------------------------------------------
-- Hands out an event once, with what its notification needs, or null when
-- there is nothing (left) to send. No habit names, notes, moods or photos.
create function public.claim_push_event(event uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  e private.push_events;
begin
  update private.push_events
     set claimed_at = now()
   where id = event
     and claimed_at is null
     -- Old news isn't worth a notification.
     and created_at > now() - interval '1 hour'
  returning * into e;

  if e.id is null or private.blocked_between(e.recipient_id, e.actor_id) then
    return null;
  end if;

  -- Taken back before it went out.
  if e.kind = 'groove' and not exists (
    select 1 from public.grooves
     where post_id = e.post_id and user_id = e.actor_id
  ) then
    return null;
  end if;
  if e.kind = 'follow' and not exists (
    select 1 from public.follows
     where follower_id = e.actor_id and followee_id = e.recipient_id
  ) then
    return null;
  end if;

  return (
    select jsonb_build_object(
      'kind', e.kind,
      'name', coalesce(nullif(trim(u.display_name), ''), '@' || u.username),
      'username', u.username,
      'post', e.post_id,
      'date', (select checked_date from public.posts where id = e.post_id),
      -- Other people who grooved the same post.
      'others', (
        select count(*) from public.grooves
         where post_id = e.post_id
           and user_id not in (e.actor_id, e.recipient_id)
      ),
      'devices', coalesce((
        select jsonb_agg(jsonb_build_object(
          'fid', d.fid,
          'language', d.language,
          'silent', not (
            (now() at time zone 'utc'
              + make_interval(mins => d.utc_offset_minutes))::time
            between time '07:00' and time '21:59:59.999999'
          )
        ))
        from public.push_devices d
        where d.user_id = e.recipient_id
      ), '[]'::jsonb)
    )
    from public.users u
    where u.id = e.actor_id and u.username is not null
  );
end;
$$;

revoke execute on function public.claim_push_event(uuid)
  from public, anon, authenticated;
grant execute on function public.claim_push_event(uuid) to service_role;
grant select, delete on public.push_devices to service_role;
