# CLAUDE.md — Bakas

Bakas is an offline-first Flutter habit tracker where every day you show up becomes a memory
you can step back into. **PROJECT_PLAN.md is the source of truth** for scope, design, stack and
milestones. Read it before starting a task. If chat conflicts with it, ask Sainty.

## Ground rules (PROJECT_PLAN.md §2)

1. **Commits:** never add `Co-Authored-By` lines or any Claude / Claude Code attribution to
   commits or PRs. Sainty is the only author.
2. **Never touch the production Supabase project.** Use `bakas-dev` only.
3. Work **one milestone task at a time**. After each task: format → analyze → test → report.
4. Don't add a dependency that isn't in PROJECT_PLAN.md §4 without asking.
5. Every feature ships with tests. No task is done with failing analyze or tests.
6. Stay faithful to the design system. No hard-coded colors, sizes or fonts in widgets — use
   theme tokens (`lib/core/theme/`).
7. When unsure about product behavior, ask — don't invent features.
8. No hard-coded user-facing strings — everything goes through ARB files (`en`, `fil`) in
   `lib/l10n/arb/`, read with `context.l10n.<key>`. Only `Brand.wordmark` lives outside ARB.
9. Never block the UI on the network. Every screen works offline or shows a friendly offline state.
10. Stay inside the current milestone's scope. Roadmap items are context, not tasks.
11. **No ORM** (no Prisma, no Drizzle). Talk to Supabase via `supabase_flutter` + RLS. Schema
    changes are SQL files in `supabase/migrations/` (Supabase CLI) — the single source of truth.
12. Build screens to match the design reference (`docs/design/`). If a screen or state isn't
    designed, ask before inventing one.

Items marked **[DECIDE]** in PROJECT_PLAN.md §11 are open — ask before building on them.

## Stack

Flutter stable (Dart 3, Impeller) · `flutter_riverpod` + `riverpod_generator` · `go_router` ·
`supabase_flutter` · `drift` (SQLite, offline-first) · `freezed` + `json_serializable` ·
`CustomPainter` grid · GLSL fragment shaders · `very_good_analysis` ·
tests: `flutter_test`, `mocktail`, `alchemist` (goldens), `integration_test`, Maestro.

Later milestones add (from §4, only when their task starts): `flutter_animate`, `image_picker`,
`cached_network_image`, `record`, `just_audio`, `geolocator`, `flutter_local_notifications`,
FCM, `sentry_flutter`, `posthog_flutter`, `google_fonts`.

LLM / AI calls happen only in Supabase Edge Functions — never ship API keys in the app.

## Folder structure (feature-first)

```
lib/
  main.dart                # ProviderScope + runApp
  app.dart                 # MaterialApp (→ .router in M1), theme
  core/
    brand.dart             # untranslated brand constants
    theme/                 # tokens.dart, app_theme.dart (day/night), typography
    router/  supabase/  db/  sync/  utils/
  features/<feature>/      # auth, habits (+ grid/), memories, community, profile, ai
    data/                  # repositories, DTOs
    domain/                # models, logic
    presentation/          # screens, widgets, providers
  shared/widgets/          # buttons, cards, sheets, empty states
test/                      # mirrors lib/
integration_test/  maestro/  shaders/  supabase/migrations/
docs/                      # PRD.md, TRD.md, design/
```

## Commands

```bash
flutter pub get
flutter gen-l10n                                           # after editing lib/l10n/arb/*.arb
dart run build_runner build --delete-conflicting-outputs   # riverpod / freezed / drift codegen
flutter run --dart-define-from-file=.env                   # .env copied from .env.example (dev keys only)
```

Verification after every task, in this order (CI runs the first three):

```bash
dart format --set-exit-if-changed .
flutter analyze
flutter test
flutter test --update-goldens   # only when a UI change is intended — say so in the report
                                # (CI checks goldens/ci; goldens/macos are checked locally)
```

Visual check after UI tasks:
`adb exec-out screencap -p > shot.png` (Android) · `xcrun simctl io booted screenshot shot.png` (iOS).

## Conventions

- **Architecture:** UI reads from Drift; Riverpod streams Drift queries. All writes go to Drift
  first, then a sync queue pushes to Supabase. Conflicts: last-write-wins on `updated_at`;
  check-ins unique per (habit_id, date).
- **Privacy:** personal notes, voice memos and mood stay in Drift only (on device).
- **Routing:** every screen is an `AppRoute` (`lib/core/router/app_route.dart`, named after its
  design artboard). Navigate by name: `context.goNamed(AppRoute.x.name, pathParameters: …)`.
  Replace a route's `StubScreen` when its real screen is built. Screen states are not routes.
- **Generated code** (`*.g.dart`, `*.freezed.dart`, `lib/l10n/gen/`) is gitignored — run
  `flutter gen-l10n` and `build_runner` after pulling.
- **Auth:** `AuthRepository` (`features/auth/data/`) is the only code that talks to Supabase
  Auth. Routing reads `AuthStatus` from the stored session (offline-safe); redirect rules live
  in `core/router/auth_redirect.dart`. Tests use `test/helpers/pump_app.dart` with a fake repo —
  never a real Supabase client.
- **Drift:** tables in `core/db/tables/`, DAOs in `core/db/daos/`. Synced tables use
  `SyncColumns` (client UUID, UTC `createdAt`/`updatedAt`, `deletedAt` tombstone — never hard
  delete). Days are `LocalDate` (`yyyy-MM-dd`). Changing a table: bump `schemaVersion`, run
  `dart run drift_dev make-migrations`, write the step, commit `drift_schemas/`.
  DAO tests use `test/core/db/test_database.dart` (in-memory).
- **Migrations:** `supabase/migrations/<timestamp>_<name>.sql`, RLS on every table, clients get
  column-level grants only for fields they may edit.
- **Providers:** use `riverpod_generator` (`@riverpod`), not hand-written providers.
- **Models:** `freezed` + `json_serializable`. Generated files (`*.g.dart`, `*.freezed.dart`)
  are excluded from analysis.
- **Shared widgets** (`lib/shared/widgets/`, built from the design canvas): `BakasButton`
  (primary / accent / secondary / text), `BakasIconButton`, `BakasCard` (raised / filled),
  `BakasSheet` + `showBakasSheet`, `EmptyState`. Reuse them; new shared widgets get a golden
  test via `test/helpers/golden.dart` (day, night, 1.5× text).
- **Strings:** add every key to `app_en.arb` (with an `@key` description) and `app_fil.arb`.
  Generated code in `lib/l10n/gen/` is gitignored; import `package:bakas/l10n/l10n.dart`.
- **Theme:** colors via `context.palette.<role>` (day/night aware; grid: `gridLevel(0–4)`),
  text via `Theme.of(context).textTheme` (Inter scale), `.serif` for memory titles, `.mono`
  for dates/numbers, `context.bakasText.wordmark`. `Spacing`, `Radii`, `GridMetrics` from
  `tokens.dart`. Night theme: 22:00–05:00 or system dark (`ambient_mode.dart`). Fonts are
  bundled in `assets/fonts/` (no runtime downloads).
- **Motion:** springs, 150–600 ms, haptic on meaningful actions, respect Reduce Motion.
- **Low-end first:** must run smoothly on a ₱8–10k Android phone; disable shaders on low-end.
- **Env:** `--dart-define-from-file=.env`; read with `String.fromEnvironment`. Never commit `.env`.
- **Tests:** unit (logic, repos with mocktail), widget (loading/empty/error/data states),
  golden (day + night, small + large text scale), integration, Maestro E2E.

## Git workflow

- Branches: `main` (releases) ← `develop` ← `feature/<milestone>-<short-name>`.
- Conventional Commits: `feat:`, `fix:`, `chore:`, `test:`, `docs:`, `ci:`. Small, logical commits.
- One task per PR into `develop`; CI must pass; Sainty reviews and merges.
- No `Co-Authored-By` or Claude attribution anywhere.
