-- Communities (PROJECT_PLAN §5.1, M5): public groups about one kind of habit.
--
-- Decided Dec 2026:
--   * We seed the list (below); users only join and leave.
--   * Sharing a check-in photo can also send it to communities the author
--     joined. Members see it even if they don't follow the author, while
--     the author is still a member, their grid is public and neither has
--     blocked the other. Hide, report, auto-hide and grooves work as in
--     the friends feed (they all go through private.can_see_post).
--   * Only member counts are shown, never who joined.
--   * A post shared to a community lets its members read that one habit
--     and its check-in days (the card's "DAY n" and two-week strip).

-- ---------------------------------------------------------------------------
-- Communities
-- ---------------------------------------------------------------------------
create table public.communities (
  id            uuid primary key default gen_random_uuid(),
  slug          text not null unique check (slug ~ '^[a-z0-9-]{2,40}$'),
  name          text not null check (char_length(name) between 1 and 40),
  description   text not null check (char_length(description) <= 160),
  -- The kind of habit, shown under the name ("GYM").
  topic         text not null check (char_length(topic) between 1 and 20),
  -- A habit color, `#RRGGBB` like habits.color (HabitColor in the app).
  color         text not null check (color ~ '^#[0-9A-Fa-f]{6}$'),
  sort          smallint not null default 0,
  -- Kept by the trigger on community_members.
  member_count  integer not null default 0,
  created_at    timestamptz not null default now()
);

comment on table public.communities is
  'Seeded habit-topic groups. Users join them; only we add them.';

alter table public.communities enable row level security;

create policy "Signed-in users read communities"
  on public.communities for select to authenticated
  using (true);

revoke all on public.communities from anon, authenticated;
grant select on public.communities to authenticated;

-- ---------------------------------------------------------------------------
-- Members
-- ---------------------------------------------------------------------------
create table public.community_members (
  community_id  uuid not null references public.communities (id)
                on delete cascade,
  user_id       uuid not null default auth.uid()
                references auth.users (id) on delete cascade,
  joined_at     timestamptz not null default now(),
  primary key (community_id, user_id)
);

create index community_members_user on public.community_members (user_id);

comment on table public.community_members is
  'Who joined which community. Each user only sees their own rows.';

alter table public.community_members enable row level security;

create policy "Users read their own memberships"
  on public.community_members for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "Users join communities"
  on public.community_members for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "Users leave communities"
  on public.community_members for delete to authenticated
  using ((select auth.uid()) = user_id);

revoke all on public.community_members from anon, authenticated;
grant select, delete on public.community_members to authenticated;
grant insert (community_id) on public.community_members to authenticated;

-- Whether [who] is a member of [community].
create function private.is_member(community uuid, who uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.community_members m
     where m.community_id = community and m.user_id = who
  );
$$;

revoke execute on function private.is_member(uuid, uuid) from public, anon;
grant execute on function private.is_member(uuid, uuid) to authenticated;

create function private.count_members()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    update public.communities
       set member_count = member_count + 1
     where id = new.community_id;
  else
    update public.communities
       set member_count = greatest(member_count - 1, 0)
     where id = old.community_id;
  end if;
  return null;
end;
$$;

revoke execute on function private.count_members() from public, anon, authenticated;

create trigger count_members
  after insert or delete on public.community_members
  for each row execute function private.count_members();

-- ---------------------------------------------------------------------------
-- Posts shared to a community
-- ---------------------------------------------------------------------------
create table public.community_posts (
  post_id       uuid not null references public.posts (id) on delete cascade,
  community_id  uuid not null references public.communities (id)
                on delete cascade,
  created_at    timestamptz not null default now(),
  primary key (post_id, community_id)
);

create index community_posts_community
  on public.community_posts (community_id, created_at desc);

comment on table public.community_posts is
  'Which communities a shared check-in photo was sent to.';

alter table public.community_posts enable row level security;

-- Members list what was shared to their communities; the post itself is
-- still filtered by the posts policy.
create policy "Members read their communities' posts"
  on public.community_posts for select to authenticated
  using (private.is_member(community_id, (select auth.uid())));

-- Only the author, only to communities they joined.
create policy "Authors share to their communities"
  on public.community_posts for insert to authenticated
  with check (
    private.is_member(community_id, (select auth.uid()))
    and exists (
      select 1 from public.posts p
       where p.id = post_id and p.user_id = (select auth.uid())
    )
  );

create policy "Authors take back community shares"
  on public.community_posts for delete to authenticated
  using (
    exists (
      select 1 from public.posts p
       where p.id = post_id and p.user_id = (select auth.uid())
    )
  );

revoke all on public.community_posts from anon, authenticated;
grant select, delete on public.community_posts to authenticated;
grant insert (post_id, community_id) on public.community_posts
  to authenticated;

-- Whether the viewer and [author] are both in a community [author] shared
-- their post for [habit] on [day] to, [author]'s grid is public, and
-- neither blocked the other. Leave [day] null for any of the habit's
-- posts (reading the habit and its check-ins).
create function private.shared_to_my_community(
  author uuid,
  habit uuid,
  day date
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
      from public.posts p
      join public.community_posts cp on cp.post_id = p.id
      join public.users u on u.id = p.user_id
     where p.user_id = author
       and p.habit_id = habit
       and (day is null or p.checked_date = day)
       and (day is not null or p.hidden_at is null)
       and u.grid_public
       and private.is_member(cp.community_id, (select auth.uid()))
       and private.is_member(cp.community_id, author)
  )
  and not private.blocked_between((select auth.uid()), author);
$$;

revoke execute on function private.shared_to_my_community(uuid, uuid, date)
  from public, anon;
grant execute on function private.shared_to_my_community(uuid, uuid, date)
  to authenticated;

-- Posts (and so their photos, grooves and reports) reach community members.
create or replace function private.can_see_post(
  author uuid,
  habit uuid,
  day date
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select ((select auth.uid()) = author
          or private.can_see_grid(author)
          or private.shared_to_my_community(author, habit, day))
     and exists (
       select 1
         from public.check_ins c
         join public.habits h on h.id = c.habit_id
        where c.habit_id = habit
          and c.checked_date = day
          and c.deleted_at is null
          and h.deleted_at is null
     );
$$;

-- The habit behind a community post, for the card's streak and strip.
create policy "Community members read shared habits"
  on public.habits for select to authenticated
  using (private.shared_to_my_community(user_id, id, null));

create policy "Community members read shared check-ins"
  on public.check_ins for select to authenticated
  using (private.shared_to_my_community(user_id, habit_id, null));

-- ---------------------------------------------------------------------------
-- The starter list
-- ---------------------------------------------------------------------------
insert into public.communities (slug, name, description, topic, color, sort)
values
  ('gym-rats-ph', 'Gym rats PH',
   'Show up, lift, leave a bakas. Any gym, any level.', 'GYM', '#3CCF6E', 1),
  ('daily-readers', 'Daily readers',
   'A few pages a day counts. Share the book, the spot, the cup of coffee.',
   'READ', '#FBC433', 2),
  ('morning-runners', 'Morning runners',
   'Before the heat and the traffic. Every kilometre counts.', 'RUN',
   '#2AA8E8', 3),
  ('lakad-lang', 'Lakad lang',
   'Walks, steps, the long way home.', 'WALK', '#14B8A6', 4),
  ('ipon-gang', 'Ipon gang',
   'Saving a little every day, together.', 'SAVE', '#8B5CF6', 5),
  ('language-learners', 'Language learners',
   'A word, a lesson, a conversation a day.', 'STUDY', '#E8472A', 6);
