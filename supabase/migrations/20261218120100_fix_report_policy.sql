-- Reporting reads the post through a security definer helper: as the
-- caller, a post they already hid (or that reports hid) is invisible, which
-- refused the report.
create function private.can_report(post uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.posts p
     where p.id = post
       and p.user_id <> (select auth.uid())
       and private.can_see_post(p.user_id, p.habit_id, p.checked_date)
  );
$$;

revoke execute on function private.can_report(uuid) from public, anon;
grant execute on function private.can_report(uuid) to authenticated;

drop policy "Users report posts they can see" on public.reports;
create policy "Users report posts they can see"
  on public.reports for insert to authenticated
  with check (
    (select auth.uid()) = reporter_id
    and private.can_report(post_id)
  );
