-- Bakas: a way in for app store reviewers (docs/BETA.md, decided Jan 2027).
--
-- Reviewers can't receive emailed codes. The `review-sign-in` Edge Function
-- signs in one account, and only that one, with a fixed code kept in the
-- project's secrets. These functions are its database side; only the service
-- role can call them.

-- Every try, right or wrong, so the six digits can't be guessed.
create table private.review_attempts (
  tried_at  timestamptz not null default now()
);

comment on table private.review_attempts is
  'Recent tries at the store reviewers'' sign-in code. Cleared on success.';

alter table private.review_attempts enable row level security;
revoke all on private.review_attempts from public, anon, authenticated;

-- Counts a try. False once there were five in the last 15 minutes.
create function public.start_review_attempt()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- One at a time, so parallel guesses can't slip past the count.
  lock table private.review_attempts in exclusive mode;
  delete from private.review_attempts
   where tried_at < now() - interval '15 minutes';
  if (select count(*) from private.review_attempts) >= 5 then
    return false;
  end if;
  insert into private.review_attempts default values;
  return true;
end;
$$;

-- Gives [account] a username unless it has one, as `claim_username` does.
create function private.name_review_account(
  account uuid,
  handle text,
  shown_as text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (select 1 from public.users
              where id = account and username is not null) then
    return;
  end if;
  if exists (select 1 from public.users where username = handle) then
    handle := handle || '_' || left(md5(account::text), 6);
  end if;
  update public.users
     set username = handle, display_name = shown_as
   where id = account;
  update auth.users
     set raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb)
                              || jsonb_build_object('username', handle)
   where id = account;
end;
$$;

-- Fills the review account with two habits and four weeks of check-ins up to
-- the day before [today], and has it follow a sample friend with one shared
-- photo. Runs at every review sign-in, so it also puts back what the last
-- reviewer deleted, blocked or reported. Returns the friend's photo path.
create function public.prepare_review_account(
  review_email text,
  friend_email text,
  today date
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  reviewer uuid;
  friend uuid;
  walk uuid;
  pages uuid;
  sketch uuid;
  photo text;
begin
  select id into strict reviewer from auth.users where email = review_email;
  select id into strict friend from auth.users where email = friend_email;
  walk := md5(reviewer::text || ':walk')::uuid;
  pages := md5(reviewer::text || ':pages')::uuid;
  sketch := md5(friend::text || ':sketch')::uuid;
  photo := friend::text || '/sample.jpg';

  perform private.name_review_account(reviewer, 'app_review', 'App Review');
  perform private.name_review_account(friend, 'bakas_sample', 'Bakas Sample');

  insert into public.habits
    (id, user_id, name, icon, color, frequency, created_at, updated_at)
  values
    (walk, reviewer, 'Morning walk', 'run', '#E8472A', 'daily',
     now() - interval '28 days', now()),
    (pages, reviewer, 'Read 20 pages', 'book', '#2AA8E8', 'daily',
     now() - interval '28 days', now()),
    (sketch, friend, 'Sketch something', 'pen', '#8B5CF6', 'daily',
     now() - interval '28 days', now())
  on conflict (id) do update
    set deleted_at = null, is_active = true, updated_at = now()
    where habits.deleted_at is not null or not habits.is_active;

  -- A current streak on each, with a few missed days before it.
  insert into public.check_ins
    (id, habit_id, user_id, checked_date, created_at, updated_at)
  select gen_random_uuid(), h.id, h.owner, today - ago,
         now() - make_interval(days => ago), now() - make_interval(days => ago)
    from (values (walk, reviewer, 9), (pages, reviewer, 5),
                 (sketch, friend, 12)) as h (id, owner, streak)
   cross join generate_series(1, 28) as ago
   where ago <= h.streak or (ago > h.streak + 1 and ago % 4 <> 0)
  on conflict (habit_id, checked_date) do nothing;

  delete from public.blocks
   where (blocker_id, blocked_id) in ((reviewer, friend), (friend, reviewer));
  insert into public.follows (follower_id, followee_id)
  values (reviewer, friend)
  on conflict do nothing;

  -- A fresh post, unhidden and without the last reviewer's report.
  delete from public.reports
   where reporter_id = reviewer and reported_user_id = friend;
  delete from public.posts where user_id = friend;
  insert into public.posts (id, user_id, habit_id, checked_date, photo_path)
  values (gen_random_uuid(), friend, sketch, today - 1, photo);

  -- The API refuses a delete without a condition.
  delete from private.review_attempts where tried_at <= now();

  return jsonb_build_object(
    'photo_path', photo,
    'has_photo', exists (select 1 from storage.objects
                          where bucket_id = 'shared-photos' and name = photo)
  );
end;
$$;

revoke execute on function public.start_review_attempt()
  from public, anon, authenticated;
revoke execute on function private.name_review_account(uuid, text, text)
  from public, anon, authenticated;
revoke execute on function public.prepare_review_account(text, text, date)
  from public, anon, authenticated;
grant execute on function public.start_review_attempt() to service_role;
grant execute on function public.prepare_review_account(text, text, date)
  to service_role;
