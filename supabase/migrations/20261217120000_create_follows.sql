-- Bakas: follows and who can see a grid (PROJECT_PLAN §5.1, decided Dec 2026).
--
--   * Following is one-way and needs no approval (as in Groove).
--   * Followers see a user's habits and check-in days — their grid — while
--     users.grid_public is on (Settings › "Friends can see my grid", on by
--     default). Notes, photos, moods and voice memos never reach the server.
--   * Profiles (users) stay readable by every signed-in user, so people can
--     be found by username.

-- ---------------------------------------------------------------------------
-- Grid privacy
-- ---------------------------------------------------------------------------
alter table public.users
  add column grid_public boolean not null default true;

comment on column public.users.grid_public is
  'Whether followers can see this user''s habits and check-in days.';

grant update (grid_public) on public.users to authenticated;

-- ---------------------------------------------------------------------------
-- Follows
-- ---------------------------------------------------------------------------
create table public.follows (
  follower_id  uuid not null default auth.uid()
               references auth.users (id) on delete cascade,
  followee_id  uuid not null references auth.users (id) on delete cascade,
  created_at   timestamptz not null default now(),
  primary key (follower_id, followee_id),
  check (follower_id <> followee_id)
);

create index follows_followee on public.follows (followee_id);

comment on table public.follows is
  'Who follows whom. One-way, no approval.';

alter table public.follows enable row level security;

-- Each side sees the follows they are part of (for counts later); nobody
-- else's.
create policy "Users see follows they are part of"
  on public.follows for select to authenticated
  using ((select auth.uid()) in (follower_id, followee_id));

create policy "Users follow as themselves"
  on public.follows for insert to authenticated
  with check ((select auth.uid()) = follower_id);

create policy "Users unfollow as themselves"
  on public.follows for delete to authenticated
  using ((select auth.uid()) = follower_id);

revoke all on public.follows from anon, authenticated;
grant select, delete on public.follows to authenticated;
grant insert (followee_id) on public.follows to authenticated;

-- ---------------------------------------------------------------------------
-- Followers read shared grids
-- ---------------------------------------------------------------------------
-- Whether the caller may see [owner]'s grid: they follow them and the grid
-- is public. Security definer so the policies below don't depend on the
-- caller's access to users and follows; stable, so it's planned once.
create function public.can_see_grid(owner uuid)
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
  );
$$;

revoke execute on function public.can_see_grid(uuid) from public, anon;
grant execute on function public.can_see_grid(uuid) to authenticated;

create policy "Followers read shared habits"
  on public.habits for select to authenticated
  using (public.can_see_grid(user_id));

create policy "Followers read shared check-ins"
  on public.check_ins for select to authenticated
  using (public.can_see_grid(user_id));
