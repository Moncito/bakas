-- Bakas: users (profiles) — ported from Groove supabase/schema.sql + rls.sql.
--
-- Changes from Groove:
--   * username is NULL until the Username onboarding step (Groove derived it
--     from the email prefix, which can collide and break sign-up).
--   * username format is enforced here: 3–20 chars, lowercase a–z, 0–9, _.
--   * updated_at for offline sync (last-write-wins, PROJECT_PLAN.md §5.2).
--   * Clients may update only profile fields — never is_pro, username or ids.
--   * claim_username() sets the username atomically and mirrors it into the
--     auth user's metadata so the app can route offline.

-- ---------------------------------------------------------------------------
-- Table
-- ---------------------------------------------------------------------------
create table public.users (
  id            uuid primary key references auth.users (id) on delete cascade,
  username      text unique
                check (username ~ '^[a-z0-9_]{3,20}$'),
  display_name  text check (char_length(display_name) <= 50),
  bio           text check (char_length(bio) <= 160),
  avatar_url    text,
  is_pro        boolean not null default false,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

comment on table public.users is
  'Public profile for each auth user. Created by trigger on sign-up.';
comment on column public.users.username is
  'Unique handle, NULL until the user finishes the Username onboarding step.';

-- ---------------------------------------------------------------------------
-- updated_at
-- ---------------------------------------------------------------------------
create function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger users_set_updated_at
  before update on public.users
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Create a profile row for every new auth user
-- ---------------------------------------------------------------------------
create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.users (id, display_name, avatar_url)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name'),
    new.raw_user_meta_data ->> 'avatar_url'
  );
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------
alter table public.users enable row level security;

-- Profiles are readable so friends can see each other (as in Groove).
-- Revisit with the private/public profile decision (PROJECT_PLAN.md §5.1).
create policy "Profiles are readable by signed-in users"
  on public.users for select
  to authenticated
  using (true);

create policy "Users can update their own profile"
  on public.users for update
  to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- Rows are created by the trigger and deleted by the auth.users cascade.
-- Column-level grants: clients may only edit profile fields.
revoke insert, update, delete on public.users from anon, authenticated;
grant update (display_name, bio, avatar_url) on public.users to authenticated;

-- ---------------------------------------------------------------------------
-- claim_username(new_username)
-- Sets the caller's username once and mirrors it into auth user metadata.
-- Errors: 23505 username taken · 23514 invalid format · 28000 not signed in.
-- ---------------------------------------------------------------------------
create function public.claim_username(new_username text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  normalized text := lower(trim(new_username));
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;

  update public.users
     set username = normalized
   where id = uid;

  update auth.users
     set raw_user_meta_data =
           coalesce(raw_user_meta_data, '{}'::jsonb)
           || jsonb_build_object('username', normalized)
   where id = uid;
end;
$$;

revoke execute on function public.claim_username(text) from public, anon;
grant execute on function public.claim_username(text) to authenticated;
