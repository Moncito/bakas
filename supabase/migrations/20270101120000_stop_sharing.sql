-- Bakas: taking back a shared photo (PROJECT_PLAN §5.1, decided Jan 2027).
--
--   * Stopping sharing deletes the post (and with it its grooves, hides and
--     community shares); the app removes the photo from Storage.
--   * Undoing a check-in, or deleting a habit, deletes its posts for good.
--     They were only hidden before, and came back with the next check-in.
--   * Open reports outlive the post: why and who, never the photo, until a
--     moderator has reviewed them.

-- ---------------------------------------------------------------------------
-- Undone check-ins and deleted habits take their posts with them
-- ---------------------------------------------------------------------------
create function private.delete_posts_of_deleted()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_table_name = 'check_ins' then
    delete from public.posts p
     where p.habit_id = new.habit_id
       and p.checked_date = new.checked_date;
  else
    delete from public.posts p where p.habit_id = new.id;
  end if;
  return null;
end;
$$;

revoke execute on function private.delete_posts_of_deleted()
  from public, anon, authenticated;

create trigger delete_posts_of_undone
  after update of deleted_at on public.check_ins
  for each row
  when (new.deleted_at is not null and old.deleted_at is null)
  execute function private.delete_posts_of_deleted();

create trigger delete_posts_of_deleted
  after update of deleted_at on public.habits
  for each row
  when (new.deleted_at is not null and old.deleted_at is null)
  execute function private.delete_posts_of_deleted();

-- ---------------------------------------------------------------------------
-- Reports outlive the post
-- ---------------------------------------------------------------------------
-- post_id stays as the key that groups them. New reports still need a post
-- the reporter can see (private.can_report).
alter table public.reports drop constraint reports_post_id_fkey;

create index reports_post on public.reports (post_id);

comment on column public.reports.post_id is
  'The reported post. No foreign key: open reports outlive a post its '
  'author took down.';

-- Reviewed reports go with their post; open ones of a post that is gone go
-- once they are reviewed.
create function private.clear_reviewed_reports()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_table_name = 'posts' then
    delete from public.reports r
     where r.post_id = old.id and r.status <> 'open';
  elsif not exists (
    select 1 from public.posts p where p.id = new.post_id
  ) then
    delete from public.reports r where r.id = new.id;
  end if;
  return null;
end;
$$;

revoke execute on function private.clear_reviewed_reports()
  from public, anon, authenticated;

create trigger clear_reviewed_reports
  after delete on public.posts
  for each row execute function private.clear_reviewed_reports();

create trigger clear_reviewed_report
  after update of status on public.reports
  for each row
  when (new.status <> 'open')
  execute function private.clear_reviewed_reports();

drop view private.moderation_queue;

create view private.moderation_queue
with (security_invoker = true)
as
select
  r.post_id,
  author.username                        as author,
  r.reported_user_id                     as author_id,
  p.id is null                           as taken_down,
  p.photo_path,
  p.checked_date,
  p.created_at                           as posted_at,
  p.hidden_at,
  count(r.id)                            as open_reports,
  array_agg(distinct r.reason)           as reasons,
  min(r.created_at)                      as first_reported_at
from public.reports r
left join public.posts p on p.id = r.post_id
left join public.users author on author.id = r.reported_user_id
where r.status = 'open'
group by r.post_id, r.reported_user_id, p.id, author.username
order by count(r.id) desc, min(r.created_at);

revoke all on private.moderation_queue from public, anon, authenticated;

comment on view private.moderation_queue is
  'Posts with open reports, most reported first; taken_down when the author '
  'already removed the post. To act: delete the post (and its photo in '
  'Storage) or clear posts.hidden_at, then set the reports'' status to '
  'actioned or dismissed. Reports of a post that is gone are deleted then.';

-- ---------------------------------------------------------------------------
-- Posts left hidden by earlier undone check-ins and deleted habits
-- ---------------------------------------------------------------------------
delete from public.posts p
 where not exists (
   select 1
     from public.check_ins c
     join public.habits h on h.id = c.habit_id
    where c.habit_id = p.habit_id
      and c.checked_date = p.checked_date
      and c.deleted_at is null
      and h.deleted_at is null
 );
