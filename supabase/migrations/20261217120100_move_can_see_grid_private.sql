-- can_see_grid() is only for the follower policies on habits and check_ins.
-- In `public` it was also callable as /rest/v1/rpc/can_see_grid (advisor
-- 0029); a schema the API doesn't expose keeps it internal. Policies run it
-- as the caller, so signed-in users keep USAGE and EXECUTE.
create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

alter function public.can_see_grid(uuid) set schema private;
