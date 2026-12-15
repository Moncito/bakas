-- Streak freezes (PROJECT_PLAN §6.4, decided Dec 2026: one a month across
-- all habits). A frozen day is a check-in row marked `frozen`: it keeps the
-- habit's streak going but isn't a day lit — the grid shows it as an
-- outline. It syncs like any check-in (last write wins on updated_at).
alter table public.check_ins
  add column frozen boolean not null default false;

comment on column public.check_ins.frozen is
  'A streak freeze: counts for the streak, not as a day lit.';

grant insert (frozen), update (frozen) on public.check_ins to authenticated;
