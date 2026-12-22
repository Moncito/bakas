# Bakas — Technical Requirements (TRD)

> Skeleton pre-filled from PROJECT_PLAN.md. Sections marked **TODO** are filled in as the
> milestones land. **[DECIDE]** = open (PROJECT_PLAN.md §11).

## 1. Stack

| Layer | Choice |
|---|---|
| Framework | Flutter stable, Dart 3, Impeller |
| State | `flutter_riverpod` + `riverpod_generator` |
| Navigation | `go_router` |
| Backend | Supabase via `supabase_flutter` (no ORM) |
| Local DB | `drift` (SQLite) |
| Models | `freezed` + `json_serializable` |
| Grid | `CustomPainter` |
| Effects | GLSL fragment shaders (glow / light / wear-in) |
| Lints / tests | `very_good_analysis`; `flutter_test`, `mocktail`, `alchemist`, `integration_test`, Maestro |

Bundle ID: `com.blacksaint.bakas` (Android + iOS).

## 2. Architecture

Feature-first: `lib/features/<feature>/{data,domain,presentation}`, shared code in `lib/core/`
and `lib/shared/`. See CLAUDE.md for the tree.

### 2.1 Data ownership **[DECIDE: confirm]**

| Data | Where | Visible to |
|---|---|---|
| Habits, check-in dates, streaks, grid | Drift + Supabase | User; friends if profile public |
| Photos the user chooses to post | Supabase Storage | Friends / community |
| Personal notes, voice memos, mood | Drift only | Only the user |
| Encrypted backup of private data | Later | Only the user |

### 2.2 Offline-first sync

- Writes go to Drift first; a sync queue pushes to Supabase when online.
- Last-write-wins per row on `updated_at`; check-ins unique per (habit_id, date).
- UI reads only from Drift; Riverpod streams Drift queries.
- **Queue:** no separate table. Each synced row keeps `synced_updated_at`, the `updated_at` it
  had when last pushed or pulled; a row is pending while the two differ, so every local write
  queues itself by bumping `updated_at` (schema v4). Pushes mark exactly the version sent, so
  an edit made during a push stays pending.
- **Run** (`core/sync/sync_engine.dart`): push habits → push check-ins → pull habits → pull
  check-ins. Pulls page by the server's `synced_at` (stamped by a trigger, so wrong phone
  clocks don't matter), look back 1 minute for late commits, and store the cursor per user
  in the device-only `settings` table.
- **Server rules** (`supabase/migrations/…_create_habits_and_check_ins.sql`): an older
  `updated_at` never replaces a newer one; ids, owner and `created_at` never change;
  check-ins upsert on (habit_id, checked_date), so the same day checked in on two phones
  becomes one row: the phone with the other id adopts the server's and keeps its note.
  RLS: owners only; no DELETE grant (tombstones); clients can't write `synced_at`.
- **When** (`sync_controller.dart`): on sign-in / app start, on resume, 2 s after a local
  change if anything is pending, and 1 min after an offline or failed run. Never blocks the
  UI; runs never overlap. Off in demo mode and widget tests.
- Media upload policy: photos are not synced yet (Wi-Fi-only media sync comes with sharing in M5).

## 3. Data model

Start from Groove's `supabase/schema.sql` + `rls.sql`: `users`, `habits`, `check_ins`, `follows`,
`communities`, `community_members`, `reactions`; edge function `calculate-streaks`.

Additions (draft):
- `check_ins.updated_at timestamptz`
- `check_ins.mood smallint` (only if shared)
- ~~`day_context`~~: place and weather are on-device only (PROJECT_PLAN.md §5.1)
- `memory_embeddings` (pgvector) — M6 only

All schema changes are SQL migrations in `supabase/migrations/`.

### 3.1 Local database (Drift, schema v2)

| Table | Columns | Notes |
|---|---|---|
| `habits` | id, user_id, name (1–60), icon, color, frequency (`daily`/`custom`), custom_days (JSON weekdays 0=Sun), is_active, created_at, updated_at, deleted_at | Mirrors Groove `habits` + sync columns |
| `check_ins` | id, habit_id → habits, user_id, checked_date (`yyyy-MM-dd`), note, photo_path, mood (v2: rough · meh · okay · good · great), created_at, updated_at, deleted_at | Unique (habit_id, checked_date). `note`, `photo_path` and `mood` never sync (§2.1) |

- Ids are client-generated UUID v4 (rows are created offline).
- Timestamps are stored as ISO-8601 UTC text, matching Postgres `timestamptz`.
- Deletes are tombstones (`deleted_at`) so they can sync; re-checking an undone day revives
  the same row.
- `drift_schemas/` keeps a JSON snapshot per schema version; CI fails if tables change without
  one.
- **Photos (M2):** picked with the phone's own camera / library (`image_picker`), resized to
  ≤1600 px at 70 % JPEG, copied to `<documents>/photos/<uuid>.jpg`; `check_ins.photo_path`
  stores the **relative** path (iOS moves the app folder between updates). Never synced yet.
- **Supabase (M2):** `habits` and `check_ins` mirror these columns minus the private ones
  (`note`, `photo_path`, `mood`), plus server `synced_at`; `custom_days` is `smallint[]`.

## 4. Environments & secrets

- Supabase projects: `bakas-dev` (development, Claude Code) and `bakas-prod` (release only).
  **[DECIDE]** fresh projects vs reuse Groove (recommended: fresh).
- Config via `--dart-define-from-file=.env`; `.env.example` is the template; `.env` is gitignored.
- LLM / third-party keys live only in Edge Functions.

## 4A. Authentication (M1)

- Email one-time code (`signInWithOtp` → `verifyOTP`, type `email`). Google / Apple: later task.
- `public.users` row created by `on_auth_user_created` trigger; `username` NULL until onboarding.
- `claim_username(text)` (security definer) sets the username and mirrors it into auth user
  metadata, so `AuthStatus` (signedOut / needsUsername / signedIn) is derived from the stored
  session offline.
- Router redirects: signed out → Welcome; needs username → Username; signed in → never back
  to Get started screens.

## 5. Security / RLS

- RLS on every table; users read/write only their rows; friends read public grids.
- Shared locations rounded to ≈1 km.
- Account deletion removes Supabase rows, storage objects and local Drift data.
- `users`: readable by signed-in users; owners may update only `display_name`, `bio`,
  `avatar_url` (column grants — fixes Groove letting users set their own `is_pro`).
- **TODO:** port and review Groove RLS for the remaining tables with their tasks.

## 6. Performance budgets

- Target device: ₱8–10k Android, 2–3 GB RAM.
- Grid scroll at 60 fps on the low-end profile.
- Motion 150–600 ms (time-dial scrub 1:1 with finger).
- Shaders disabled on low-end; grid stays static-lit.
- Photos compressed to ~1600 px, ~70% JPEG/WebP in low-data mode.
- **TODO:** cold-start and memory budgets.

## 7. Design system

Tokens in `lib/core/theme/` (day + night palettes, "light" grid scale, type scale).
Decided (Dec 2026): Inter (UI), **Instrument Serif** (memories / day titles), Space Mono
(dates, numbers), all **bundled** in `assets/fonts/` (OFL) — no runtime font downloads.
Grid: **amber "light" scale**. Night theme: 22:00–05:00 or system dark, re-checked at each
boundary and on app resume. Full tables: PROJECT_PLAN.md §3.

Prototype-only roles (from the v1 screens on the design canvas): `inkBody` #4F4A40,
`accentInk` #B9321A, `onAccent` (ink), sheet `handle` #D3CCC1, `scrim` (ink 75 %). Control
heights 56 / 52 / 44, card radius 20, sheet radius 28.

Placeholders pending the Tokens board: night `accentSoft` (#3A1F17), night shadow, night empty
grid square (= night `surfaceRaised`), and night `inkBody`, `accentInk`, `onAccent`, `handle`,
`scrim`.

## 8. AI pipeline (M6)

- Taglish speech-to-text via Supabase Edge Function; on-device later.
- Ask-your-past: pgvector for shared data; on-device search for private notes **[DECIDE]**.

## 9. Testing & CI

- CI (GitHub Actions): `dart format --set-exit-if-changed .` → `flutter analyze` → `flutter test`.
- Unit, widget, golden (day/night, text scale), integration, Maestro E2E.
- Device matrix: 1 budget Android, 1 mid-range Android, 1 iPhone.

## 10. Monitoring

`sentry_flutter` (errors), `posthog_flutter` (funnel) — M4.
