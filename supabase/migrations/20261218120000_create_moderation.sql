-- Bakas: report, block, hide and the moderation queue (PROJECT_PLAN §6.2,
-- required by both stores for user-generated content; decided Dec 2026).
--
--   * Hide: a post disappears for the person who hid it.
--   * Report: a post with a reason. Reporting also hides it for the
--     reporter. A post reported by 3 different people hides itself for
--     everyone but its author until a moderator reviews it.
--   * Block: removes follows both ways; neither can follow or see the
--     other's grid, posts or grooves, and the blocked person can't find
--     the blocker. Undone from Settings › Blocked people.
--   * Moderators review `private.moderation_queue` in the Supabase
--     dashboard (no admin screen in the app).

-- ---------------------------------------------------------------------------
-- Blocks
-- ---------------------------------------------------------------------------
create table public.blocks (
  blocker_id  uuid not null default auth.uid()
              references auth.users (id) on delete cascade,
  blocked_id  uuid not null references auth.users (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

create index blocks_blocked on public.blocks (blocked_id);

comment on table public.blocks is
  'Who blocked whom. Only the blocker sees the row.';

alter table public.blocks enable row level security;

create policy "Users see their own blocks"
  on public.blocks for select to authenticated
  using ((select auth.uid()) = blocker_id);

create policy "Users block as themselves"
  on public.blocks for insert to authenticated
  with check ((select auth.uid()) = blocker_id);

create policy "Users unblock as themselves"
  on public.blocks for delete to authenticated
  using ((select auth.uid()) = blocker_id);

revoke all on public.blocks from anon, authenticated;
grant select, delete on public.blocks to authenticated;
grant insert (blocked_id) on public.blocks to authenticated;

-- Whether [a] and [b] blocked each other, either way.
create function private.blocked_between(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.blocks
     where (blocker_id = a and blocked_id = b)
        or (blocker_id = b and blocked_id = a)
  );
$$;

revoke execute on function private.blocked_between(uuid, uuid)
  from public, anon;
grant execute on function private.blocked_between(uuid, uuid)
  to authenticated;

-- Whether [blocker] blocked [blocked] (one way). Security definer: the
-- blocked person can't read the blocker's rows.
create function private.has_blocked(blocker uuid, blocked uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.blocks
     where blocker_id = blocker and blocked_id = blocked
  );
$$;

revoke execute on function private.has_blocked(uuid, uuid) from public, anon;
grant execute on function private.has_blocked(uuid, uuid) to authenticated;

-- A block ends following both ways.
create function private.unfollow_on_block()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.follows
   where (follower_id = new.blocker_id and followee_id = new.blocked_id)
      or (follower_id = new.blocked_id and followee_id = new.blocker_id);
  return new;
end;
$$;

revoke execute on function private.unfollow_on_block() from public, anon;

create trigger unfollow_on_block
  after insert on public.blocks
  for each row execute function private.unfollow_on_block();

-- No following across a block.
drop policy "Users follow as themselves" on public.follows;
create policy "Users follow as themselves"
  on public.follows for insert to authenticated
  with check (
    (select auth.uid()) = follower_id
    and not private.blocked_between(follower_id, followee_id)
  );

-- The blocked person can't find the blocker. (The blocker still reads the
-- profiles they blocked, for Settings › Blocked people; the app leaves
-- them out of search.)
drop policy "Profiles are readable by signed-in users" on public.users;
create policy "Profiles are readable by signed-in users"
  on public.users for select to authenticated
  using (not private.has_blocked(id, (select auth.uid())));

-- Grids stay hidden across a block even if a follow row slipped through.
create or replace function private.can_see_grid(owner uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
      from public.follows f
      join public.users u on u.id = f.followee_id
     where f.follower_id = (select auth.uid())
       and f.followee_id = owner
       and u.grid_public
  )
  and not private.blocked_between((select auth.uid()), owner);
$$;

-- ---------------------------------------------------------------------------
-- Hidden posts (per viewer)
-- ---------------------------------------------------------------------------
create table public.post_hides (
  user_id     uuid not null default auth.uid()
              references auth.users (id) on delete cascade,
  post_id     uuid not null references public.posts (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (user_id, post_id)
);

create index post_hides_post on public.post_hides (post_id);

comment on table public.post_hides is
  'Posts a user hid from their own feed.';

alter table public.post_hides enable row level security;

create policy "Users see what they hid"
  on public.post_hides for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "Users hide posts for themselves"
  on public.post_hides for insert to authenticated
  with check ((select auth.uid()) = user_id);

revoke all on public.post_hides from anon, authenticated;
grant select on public.post_hides to authenticated;
grant insert (post_id) on public.post_hides to authenticated;

-- ---------------------------------------------------------------------------
-- Auto-hidden posts
-- ---------------------------------------------------------------------------
alter table public.posts add column hidden_at timestamptz;

comment on column public.posts.hidden_at is
  'Set when enough people reported the post; cleared by a moderator.';

-- Whether the caller may see post [post]: as before (can_see_post), and
-- it isn't hidden for them — by themselves, or by reports (except to its
-- author).
create or replace function private.can_see_post_id(post uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
      from public.posts p
     where p.id = post
       and private.can_see_post(p.user_id, p.habit_id, p.checked_date)
       and (p.hidden_at is null or p.user_id = (select auth.uid()))
       and not exists (
         select 1 from public.post_hides h
          where h.post_id = p.id and h.user_id = (select auth.uid())
       )
  );
$$;

drop policy "Authors and followers read posts" on public.posts;
create policy "Authors and followers read posts"
  on public.posts for select to authenticated
  using (private.can_see_post_id(id));

-- ---------------------------------------------------------------------------
-- Reports
-- ---------------------------------------------------------------------------
create table public.reports (
  id                uuid primary key default gen_random_uuid(),
  reporter_id       uuid not null default auth.uid()
                    references auth.users (id) on delete cascade,
  post_id           uuid not null references public.posts (id)
                    on delete cascade,
  -- Filled in from the post (a trigger), so it survives as evidence.
  reported_user_id  uuid references auth.users (id) on delete cascade,
  reason            text not null check (reason in (
                      'spam', 'sexual', 'harassment', 'violence', 'other')),
  status            text not null default 'open'
                    check (status in ('open', 'actioned', 'dismissed')),
  created_at        timestamptz not null default now(),
  unique (reporter_id, post_id)
);

create index reports_open on public.reports (created_at) where status = 'open';

comment on table public.reports is
  'Reported posts, reviewed by moderators in private.moderation_queue.';

alter table public.reports enable row level security;

-- Only on posts the reporter can see (hidden ones included: reporting
-- hides the post for them right after).
create policy "Users report posts they can see"
  on public.reports for insert to authenticated
  with check (
    (select auth.uid()) = reporter_id
    and exists (
      select 1 from public.posts p
       where p.id = post_id
         and p.user_id <> (select auth.uid())
         and private.can_see_post(p.user_id, p.habit_id, p.checked_date)
    )
  );

-- Reporters can't read reports back (insert only, no returning).
revoke all on public.reports from anon, authenticated;
grant insert (post_id, reason) on public.reports to authenticated;

-- Fills in reported_user_id and hides a post once 3 different people
-- reported it.
create function private.on_report()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_when = 'BEFORE' then
    select p.user_id into new.reported_user_id
      from public.posts p where p.id = new.post_id;
    return new;
  end if;
  update public.posts p
     set hidden_at = now()
   where p.id = new.post_id
     and p.hidden_at is null
     and (select count(*) from public.reports r
           where r.post_id = new.post_id and r.status = 'open') >= 3;
  return null;
end;
$$;

revoke execute on function private.on_report() from public, anon;

create trigger fill_report
  before insert on public.reports
  for each row execute function private.on_report();

create trigger hide_reported_post
  after insert on public.reports
  for each row execute function private.on_report();

-- ---------------------------------------------------------------------------
-- Moderation queue (dashboard only: the private schema isn't exposed)
-- ---------------------------------------------------------------------------
create view private.moderation_queue
with (security_invoker = true)
as
select
  p.id                                   as post_id,
  author.username                        as author,
  p.user_id                              as author_id,
  p.photo_path,
  p.checked_date,
  p.created_at                           as posted_at,
  p.hidden_at,
  count(r.id)                            as open_reports,
  array_agg(distinct r.reason)           as reasons,
  min(r.created_at)                      as first_reported_at
from public.reports r
join public.posts p on p.id = r.post_id
left join public.users author on author.id = p.user_id
where r.status = 'open'
group by p.id, author.username
order by count(r.id) desc, min(r.created_at);

revoke all on private.moderation_queue from public, anon, authenticated;

comment on view private.moderation_queue is
  'Posts with open reports, most reported first. To act: delete the post '
  '(and its photo in Storage) or clear posts.hidden_at, then set the '
  'reports'' status to actioned or dismissed.';
