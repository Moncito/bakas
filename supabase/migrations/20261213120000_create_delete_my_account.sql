-- In-app account deletion (PROJECT_PLAN §6.2; required by Apple and Google).
--
-- Deletes the caller's auth user. Every table that belongs to a user
-- references auth.users with ON DELETE CASCADE (users, habits, check_ins),
-- so their rows go with it. Photos, notes and mood never leave the phone,
-- so there is no storage to clear here; the app erases those itself.
--
-- SECURITY DEFINER because the authenticated role can't touch auth.users.
-- It only ever deletes auth.uid(), so a user can delete no one but
-- themselves.
create function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  delete from auth.users where id = me;
end;
$$;

comment on function public.delete_my_account() is
  'Deletes the signed-in user and, by cascade, all their server data.';

revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
