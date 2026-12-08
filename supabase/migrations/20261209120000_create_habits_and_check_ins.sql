-- Bakas: habits and check-ins, synced from the on-device Drift database
-- (PROJECT_PLAN.md §5.2, docs/TRD.md §2.2).
--
-- * Rows are created offline with client UUIDs; the server never makes ids.
-- * Deletes are tombstones (deleted_at); clients never DELETE.
-- * Last write wins on updated_at: an older write never replaces a newer one.
-- * synced_at is stamped by the server on every write and is the clients'
--   pull cursor (client clocks can be wrong; the server's is the reference).
-- * Private data — notes, photos, mood — never leaves the phone, so these
--   tables have no columns for it (§5.1).

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------
create table public.habits (
  id           uuid primary key,
  user_id      uuid not null default auth.uid()
               references auth.users (id) on delete cascade,
  name         text not null check (char_length(name) between 1 and 60),
  icon         text not null check (char_length(icon) <= 40),
  color        text not null check (color ~ '^#[0-9A-Fa-f]{6}$'),
  frequency    text not null check (frequency in ('daily', 'custom')),
  -- Weekdays for 'custom', 0 = Sunday … 6 = Saturday; null for 'daily'.
  custom_days  smallint[]
               check (custom_days <@ array[0, 1, 2, 3, 4, 5, 6]::smallint[]),
  is_active    boolean not null default true,
  created_at   timestamptz not null,
  updated_at   timestamptz not null,
  deleted_at   timestamptz,
  synced_at    timestamptz not null default now()
);

create index habits_user_synced_at on public.habits (user_id, synced_at);

comment on table public.habits is
  'Habits, written by the app''s sync. Tombstoned, never deleted.';
comment on column public.habits.synced_at is
  'Server time of the last accepted write: the clients'' pull cursor.';

create table public.check_ins (
  id            uuid primary key,
  habit_id      uuid not null references public.habits (id) on delete cascade,
  user_id       uuid not null default auth.uid()
                references auth.users (id) on delete cascade,
  -- The user's local calendar day.
  checked_date  date not null,
  created_at    timestamptz not null,
  updated_at    timestamptz not null,
  deleted_at    timestamptz,
  synced_at     timestamptz not null default now(),
  unique (habit_id, checked_date)
);

create index check_ins_user_synced_at on public.check_ins (user_id, synced_at);

comment on table public.check_ins is
  'That a habit was done on a day. Notes, photos and mood stay on the phone.';

-- ---------------------------------------------------------------------------
-- Sync rules (one trigger function for both tables)
-- ---------------------------------------------------------------------------
create function public.apply_sync_write()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    -- Last write wins: drop writes older than what is stored.
    if new.updated_at < old.updated_at then
      return null;
    end if;
    -- Identity never changes after creation.
    new.id := old.id;
    new.user_id := old.user_id;
    new.created_at := old.created_at;
  end if;
  new.synced_at := clock_timestamp();
  return new;
end;
$$;

create trigger habits_apply_sync_write
  before insert or update on public.habits
  for each row execute function public.apply_sync_write();

create trigger check_ins_apply_sync_write
  before insert or update on public.check_ins
  for each row execute function public.apply_sync_write();

-- A check-in's habit and day never change either: two devices checking in
-- the same habit on the same day share one row (unique habit_id, day).
create function public.pin_check_in_identity()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.habit_id := old.habit_id;
  new.checked_date := old.checked_date;
  return new;
end;
$$;

create trigger check_ins_pin_identity
  before update on public.check_ins
  for each row execute function public.pin_check_in_identity();

-- Trigger functions are not part of the API.
revoke execute on function public.apply_sync_write() from public, anon, authenticated;
revoke execute on function public.pin_check_in_identity() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Row Level Security: owners only (friends' visibility comes with Social, M5)
-- ---------------------------------------------------------------------------
alter table public.habits enable row level security;
alter table public.check_ins enable row level security;

create policy "Users read their own habits"
  on public.habits for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "Users add their own habits"
  on public.habits for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "Users change their own habits"
  on public.habits for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "Users read their own check-ins"
  on public.check_ins for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "Users add check-ins to their own habits"
  on public.check_ins for insert to authenticated
  with check (
    (select auth.uid()) = user_id
    and exists (
      select 1 from public.habits h
      where h.id = habit_id and h.user_id = (select auth.uid())
    )
  );

create policy "Users change their own check-ins"
  on public.check_ins for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Column-level grants: clients write what the app syncs, nothing else.
-- (Upserts update every sent column, so identity columns are granted too;
-- the triggers above keep them from changing.) No DELETE: tombstones only.
revoke all on public.habits, public.check_ins from anon, authenticated;

grant select on public.habits, public.check_ins to authenticated;

grant insert (id, user_id, name, icon, color, frequency, custom_days,
              is_active, created_at, updated_at, deleted_at),
      update (id, user_id, name, icon, color, frequency, custom_days,
              is_active, created_at, updated_at, deleted_at)
  on public.habits to authenticated;

grant insert (id, habit_id, user_id, checked_date,
              created_at, updated_at, deleted_at),
      update (id, habit_id, user_id, checked_date,
              created_at, updated_at, deleted_at)
  on public.check_ins to authenticated;
