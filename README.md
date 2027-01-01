# bakas

**Bakas** (Filipino: *trace, footprint*) is a habit tracker where every day you show up becomes a
memory you can step back into.

- Build habits on a **contribution grid**; every square is a day you can open.
- Check-ins carry a photo, a note, a place, a mood (and later a Taglish voice note).
- A **time-dial** gesture scrubs through weeks, months and years.
- **Offline-first** and built to run smoothly on budget Android phones — Philippines first.

> Privacy promise: *your memories stay on your phone unless you choose to share them.*

## Status

**Milestone 0 — Setup: done.** The app boots to a placeholder screen. Next up is Milestone 1
(foundation: theme, localization, router, Supabase auth, Drift database, shared widgets).
See [`PROJECT_PLAN.md`](PROJECT_PLAN.md) §7 for all milestones.

## Stack

Flutter (stable, Dart 3) · Riverpod + riverpod_generator · go_router · Supabase (`supabase_flutter`,
no ORM — SQL migrations only) · Drift (SQLite) · freezed + json_serializable ·
very_good_analysis · mocktail · alchemist (golden tests).

Bundle ID: `com.blacksaint.bakas` (Android + iOS).

## Getting started

```bash
flutter pub get           # also generates localizations (lib/l10n/gen)
dart run build_runner build --delete-conflicting-outputs   # Riverpod / freezed / Drift code
cp .env.example .env      # bakas-dev URL + publishable key only — never commit .env
flutter run --dart-define-from-file=.env
```

**Demo mode** — see the app without Supabase or signing in: set `BAKAS_DEMO=true` in `.env`
and run as above. You're signed in as a demo user with three sample habits and a year of
check-ins, in an in-memory database that resets every launch. Release builds ignore the flag.

Code generation (Riverpod, freezed, Drift):

```bash
dart run build_runner build --delete-conflicting-outputs
```

Checks (the same ones CI runs):

```bash
dart format --set-exit-if-changed .
flutter analyze
flutter test
```

### Golden tests

Shared widgets have [alchemist](https://pub.dev/packages/alchemist) golden tests in two sets:

| Set | Rendering | Compared | Refresh |
|---|---|---|---|
| `test/**/goldens/macos/` | real fonts | locally only (`flutter test`) | `flutter test --update-goldens` on a Mac |
| `test/**/goldens/ci/` | text drawn as blocks, generated on Linux | exactly, on CI only | the **Update CI goldens** workflow (artifact) |

After an intended UI change, refresh both: update the macOS goldens locally, push the branch,
run the workflow on it, then download its `ci-goldens` artifact and commit it yourself (the
workflow never commits, so every commit stays yours):

```bash
gh workflow run update-goldens.yml --ref <your-branch>
gh run watch "$(gh run list --workflow update-goldens.yml --limit 1 --json databaseId --jq '.[0].databaseId')"
gh run download --name ci-goldens --dir test
git add 'test/**/goldens/ci/*.png' && git commit -m "test: update CI goldens"
```

Don't commit `goldens/ci` images generated on macOS — Linux anti-aliases differently, so CI
would fail.

## Push notifications (Firebase)

Android only for now (PROJECT_PLAN.md §5.1). Without these the app runs, just without push.

1. Firebase project `bakas-dev` → Android app `com.blacksaint.bakas` → put its
   `google-services.json` in `android/app/` (gitignored).
2. Project settings → Service accounts → *Generate new private key*. Paste the file's contents into
   Supabase `bakas-dev` → Edge Functions → Secrets as `FIREBASE_SERVICE_ACCOUNT`. Never commit it.
3. Once per Supabase project, tell the trigger where the function is:
   `select vault.create_secret('https://<ref>.supabase.co', 'project_url');`

The function is `supabase/functions/push`, deployed without JWT checks (each call needs an event's
one-time id). Its tests: `node --test supabase/functions/*/*_test.ts` (Node 24+).

## Store reviewers

`supabase/functions/review-sign-in` signs `review@bakas.example` in with a fixed code, the
`REVIEW_CODE` secret, and refills its sample data each time. Without the secret it is closed. Also
deployed without JWT checks. Setup: `docs/BETA.md` §10.

## Supabase (bakas-dev)

Schema lives in [`supabase/migrations/`](supabase/migrations/) — the single source of truth, no ORM.
One-time dashboard setup for email sign-in with a 6-digit code:

1. **Authentication → Sign In / Providers → Email:** enabled, "Confirm email" on.
2. **Authentication → Emails → Magic Link** template: include `{{ .Token }}` so the email
   carries the code (the app asks for the code, not a link).
3. Apply the migrations (Supabase CLI `supabase db push`, or the SQL editor in order).

The app never connects to the production project during development.

## Beta builds

`tool/build_beta.sh android|ios <build number>` — accounts, keys and steps are in
[`docs/BETA.md`](docs/BETA.md).

## Branches

| Branch | Purpose | Merges into |
|---|---|---|
| `main` | Released, store-ready code only. Every commit here is a tagged release. Never commit directly. | — |
| `develop` | Integration branch. Each finished milestone task lands here through a reviewed PR with green CI. | `main` (on release) |
| `feature/<milestone>-<short-name>` | One milestone task per branch, e.g. `feature/m0-setup`, `feature/m1-l10n`. Small Conventional Commits. Deleted after merge. | `develop` |

### Branch history

- **`feature/m0-setup`** — Milestone 0. Flutter scaffold for Android + iOS, core dependencies,
  feature-first folder structure, `CLAUDE.md`, PRD/TRD skeletons, `.env` handling, GitHub Actions
  CI (format → analyze → test), and a placeholder home screen with a widget test.
- **`feature/m1-l10n`** — Milestone 1, task 1. Localization: `flutter_localizations` + `intl`,
  ARB files for English (`en`) and Filipino (`fil`), `context.l10n` helper, iOS language list,
  CI step to generate localizations, and locale tests.
- **`feature/m1-router`** — Milestone 1, task 2. go_router with every designed screen as a named
  route (`AppRoute`), stub screens, a Riverpod-provided router, `MaterialApp.router`, CI code
  generation, and router tests.
- **`feature/m1-auth`** — Milestone 1, task 3. Supabase init from `.env`, `users` table
  migration with RLS (ported from Groove, hardened), email one-time-code sign-in, username
  claim, sign-out, auth-aware routing, and tests. No auth screens yet (waiting on designs).
- **`feature/m1-drift`** — Milestone 1, task 4. Offline-first local database: Drift with
  `habits` and `check_ins` tables, sync columns and tombstones, DAOs with live queries,
  schema snapshots for future migrations, and in-memory database tests.
- **`feature/m1-theme`** — Milestone 1, task 5. Design system: day/night palettes, amber grid
  scale, Inter / Instrument Serif / Space Mono bundled, type scale, spacing and radii from
  Groove, and ambient night mode (22:00–05:00 or system dark).
- **`feature/m1-shared-widgets`** — Milestone 1, task 6. Shared widgets from the design canvas:
  buttons, icon button, cards, bottom sheet, empty state, with alchemist golden tests in day,
  night and large text.
- **`feature/m2-tab-shell`** — Milestone 2, task 1. The design's 4-tab bar (Today, Memories,
  Friends, You) as a `StatefulShellRoute`; detail screens open full screen over the tabs;
  check-in, settings and friend profile paths aligned with the prototype.
- **`feature/m2-grid-math`** — Milestone 2, task 2. Grid, streak and date math ported from
  Groove (`lib/grid.ts`, `lib/streak.ts`, `lib/dates.ts`): Sunday-aligned 53-week grid, glow
  levels, current / best / total streaks on local calendar days, with unit tests.
- **`feature/m2-grid-painter`** — Milestone 2, task 3. `HabitGrid`: the contribution grid as one
  `CustomPainter` (light scale + glow, per-habit color, today's pulse), tap a day with a haptic,
  opens scrolled to today, goldens.
- **`feature/m2-home-demo`** — Milestone 2, task 4. The real Home screen from the prototype
  (greeting, year grid, stats, today's habits with one-tap check-in, check-in button) reading
  live from Drift, plus a developer demo mode with seeded sample data.
- **`feature/m2-check-in`** — Milestone 2, task 5. The check-in sheet from the prototype (habit
  picker, private note and mood, "Light up today"), sheet routing, and Drift schema v2 with a
  tested migration adding `check_ins.mood`.
- **`feature/m2-habit-form`** — Milestone 2, task 6. Create and edit habits from the prototype
  (name, color, every day / some days), archive and delete with confirmation, and a "New habit"
  link on Home.
- **`feature/m2-habit-detail`** — Milestone 2, task 7. Habit detail from the prototype: title,
  schedule, current / best / total / this-month tiles, the habit's own 26-week grid with month
  labels, recent bakas, and Edit.
- **`feature/m2-photo-check-in`** — Milestone 2, task 8. Photo check-ins with the phone's own
  camera and library (`image_picker`), resized for low-data mode and kept privately on the
  phone (`path_provider`), photo thumbnails on habit detail, and visible empty squares at night.

## Workflow

- Commits follow [Conventional Commits](https://www.conventionalcommits.org): `feat:`, `fix:`,
  `chore:`, `docs:`, `test:`, `ci:`.
- One task per PR into `develop`; CI must pass before merge.
- Supabase: `bakas-dev` for development, `bakas-prod` for releases only.

## Project docs

- [`PROJECT_PLAN.md`](PROJECT_PLAN.md) — source of truth: scope, design system, architecture, milestones
- [`CLAUDE.md`](CLAUDE.md) — stack, commands, conventions and ground rules
- [`docs/PRD.md`](docs/PRD.md) — product requirements
- [`docs/TRD.md`](docs/TRD.md) — technical requirements
- [`docs/design/`](docs/design/) — exported screen designs and motion spec
