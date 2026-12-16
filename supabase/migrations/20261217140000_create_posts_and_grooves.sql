-- Bakas: the Friends feed — shared check-in photos and the groove reaction
-- (PROJECT_PLAN §5.1 "Photos the user chooses to post", M5; decided Dec 2026).
--
--   * A post is one check-in photo the user chose to share (the "Share with
--     friends" switch on the check-in sheet, off by default). Notes, moods
--     and voice memos still never reach the server.
--   * Who sees a post: the author, and followers who can see the author's
--     grid (private.can_see_grid) — turning "Friends can see my grid" off
--     hides their posts too. A post whose check-in or habit was deleted
--     (tombstoned) is hidden from everyone.
--   * The photo lives in the private `shared-photos` bucket at
--     `<user_id>/<habit_id>_<checked_date>.jpg`; it can be read by whoever
--     can see the post.
--   * A groove is one person's reaction to a post, toggled on and off.

-- ---------------------------------------------------------------------------
-- Posts
-- ---------------------------------------------------------------------------
create table public.posts (
  id            uuid primary key,
  user_id       uuid not null default auth.uid()
                references auth.users (id) on delete cascade,
  habit_id      uuid not null references public.habits (id) on delete cascade,
  -- The check-in's local calendar day.
  checked_date  date not null,
  -- Object name in the `shared-photos` bucket.
  photo_path    text not null,
  created_at    timestamptz not null default now(),
  unique (habit_id, checked_date),
  -- The photo is in the author's own folder.
  check (split_part(photo_path, '/', 1) = user_id::text)
);

create index posts_user_created_at on public.posts (user_id, created_at desc);
create index posts_created_at on public.posts (created_at desc);

comment on table public.posts is
  'Check-in photos users chose to share with their followers (the feed).';

alter table public.posts enable row level security;

-- Whether the caller may see [post]: it's theirs or they can see the
-- author's grid, and its check-in and habit still exist. Security definer
-- so the storage and grooves policies below can ask about any post without
-- depending on the caller's access to habits and check_ins.
create function private.can_see_post(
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
  select ((select auth.uid()) = author or private.can_see_grid(author))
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

revoke execute on function private.can_see_post(uuid, uuid, date)
  from public, anon;
grant execute on function private.can_see_post(uuid, uuid, date)
  to authenticated;

create policy "Authors and followers read posts"
  on public.posts for select to authenticated
  using (private.can_see_post(user_id, habit_id, checked_date));

-- Only on the author's own habit, and only for a day it was checked in.
create policy "Users post their own check-ins"
  on public.posts for insert to authenticated
  with check (
    (select auth.uid()) = user_id
    and exists (
      select 1
        from public.check_ins c
       where c.habit_id = posts.habit_id
         and c.checked_date = posts.checked_date
         and c.user_id = (select auth.uid())
         and c.deleted_at is null
    )
  );

create policy "Users delete their own posts"
  on public.posts for delete to authenticated
  using ((select auth.uid()) = user_id);

revoke all on public.posts from anon, authenticated;
grant select, delete on public.posts to authenticated;
grant insert (id, habit_id, checked_date, photo_path)
  on public.posts to authenticated;

-- ---------------------------------------------------------------------------
-- Grooves
-- ---------------------------------------------------------------------------
create table public.grooves (
  post_id     uuid not null references public.posts (id) on delete cascade,
  user_id     uuid not null default auth.uid()
              references auth.users (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (post_id, user_id)
);

create index grooves_user on public.grooves (user_id);

comment on table public.grooves is
  'The groove reaction: who grooved which post.';

alter table public.grooves enable row level security;

-- Whether the caller may see the post [post] (see can_see_post).
create function private.can_see_post_id(post uuid)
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
  );
$$;

revoke execute on function private.can_see_post_id(uuid) from public, anon;
grant execute on function private.can_see_post_id(uuid) to authenticated;

create policy "Viewers of a post read its grooves"
  on public.grooves for select to authenticated
  using (private.can_see_post_id(post_id));

-- Not on one's own post.
create policy "Users groove posts they can see"
  on public.grooves for insert to authenticated
  with check (
    (select auth.uid()) = user_id
    and private.can_see_post_id(post_id)
    and not exists (
      select 1 from public.posts p
       where p.id = post_id and p.user_id = (select auth.uid())
    )
  );

create policy "Users take back their own grooves"
  on public.grooves for delete to authenticated
  using ((select auth.uid()) = user_id);

revoke all on public.grooves from anon, authenticated;
grant select, delete on public.grooves to authenticated;
grant insert (post_id) on public.grooves to authenticated;

-- ---------------------------------------------------------------------------
-- Shared photos (Storage)
-- ---------------------------------------------------------------------------
-- Private: read through signed URLs. Photos are already saved small on the
-- phone (1600 px, JPEG 70 %), so 5 MB is plenty.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('shared-photos', 'shared-photos', false, 5242880, array['image/jpeg']);

create policy "Users upload shared photos to their own folder"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'shared-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- Re-sharing a day's photo replaces it.
create policy "Users replace their own shared photos"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'shared-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- Account deletion clears the folder through the Storage API first.
create policy "Users delete their own shared photos"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'shared-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create policy "Viewers of a post read its photo"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'shared-photos'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or exists (
        select 1 from public.posts p
         where p.photo_path = name
           and private.can_see_post(p.user_id, p.habit_id, p.checked_date)
      )
    )
  );
