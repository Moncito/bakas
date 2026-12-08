-- Trigger functions run from triggers only; nobody should call them through
-- the API (/rest/v1/rpc/...). Postgres grants EXECUTE to PUBLIC by default,
-- and the Supabase security advisor flagged handle_new_user() (SECURITY
-- DEFINER) as callable by anon and authenticated.
--
-- claim_username() stays executable by authenticated on purpose: it is how
-- the app claims a username (see 20261205150000_create_users.sql).
revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.set_updated_at() from public, anon, authenticated;
