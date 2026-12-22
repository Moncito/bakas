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
FCM, `sentry_flutter`, `posthog_flutter`, `google_fonts`. LLM / AI calls happen only in
Supabase Edge Functions — never ship API keys in the app.

## Folder structure (feature-first)

```
lib/
  main.dart  app.dart      # Supabase init + ProviderScope; MaterialApp.router, theme, l10n
  core/                    # brand, theme/, router/, supabase/, db/, sync/, utils/
  features/<feature>/      # auth, habits (+ grid/), memories, community, profile, ai
    data/ domain/ presentation/
  shared/widgets/          # buttons, cards, sheet, empty state, tab bar
  l10n/arb/                # app_en.arb, app_fil.arb
test/  (mirrors lib/, helpers/)   integration_test/  maestro/  shaders/
supabase/migrations/   drift_schemas/   docs/ (PRD, TRD, design/)
```

## Commands

```bash
flutter pub get
flutter gen-l10n                                           # after editing lib/l10n/arb/*.arb
dart run build_runner build --delete-conflicting-outputs   # riverpod / freezed / drift codegen
flutter run --dart-define-from-file=.env                   # .env from .env.example (dev keys only)
# BAKAS_DEMO=true in .env: no Supabase/sign-in, seeded in-memory data (debug builds only)
```

Verification after every task, in this order (CI runs the first three):

```bash
dart format --set-exit-if-changed .
flutter analyze
flutter test
```

**Goldens** (only after an intended UI change — say so in the report): `goldens/macos` (real
fonts, local only) → `flutter test --update-goldens` on a Mac. `goldens/ci` (Linux-made, compared
exactly on CI only) → push, `gh workflow run update-goldens.yml --ref <branch>`, then
`gh run download --name ci-goldens --dir test` and commit them (README). Never commit
`goldens/ci` made on macOS; the workflow never commits (sole author).

Visual check after UI tasks: `adb exec-out screencap -p > shot.png` (Android) ·
`xcrun simctl io booted screenshot shot.png` (iOS).

## Conventions

- **Data:** UI reads from Drift (Riverpod streams); writes go to Drift first, a sync queue
  pushes to Supabase; last-write-wins on `updated_at`. Notes, voice memos and mood never sync.
- **Drift:** tables `core/db/tables/`, DAOs `core/db/daos/`. Synced tables use `SyncColumns`
  (client UUID, UTC timestamps, `deletedAt` tombstone — never hard delete). Days are
  `LocalDate`. Table change: bump `schemaVersion`, `dart run drift_dev make-migrations`, write
  the step, commit `drift_schemas/`. DAO tests: `test/core/db/test_database.dart` (in-memory).
- **Supabase:** SQL in `supabase/migrations/`, RLS on every table, column-level grants only
  for editable fields. `AuthRepository` is the only Auth client.
- **Routing:** every screen is an `AppRoute` named after its artboard; navigate by name.
  Today / Memories / Friends / You are tabs (`StatefulShellRoute`, `AppShell`); screens
  opened from a tab nest under it but use the root navigator (no tab bar). Redirects:
  `core/router/auth_redirect.dart`. Replace a `StubScreen` when its screen is built.
- **Design:** the v1 prototype canvas (PROJECT_PLAN.md §2A) is readable with the Artifact
  tool — read the artboard before building a screen. Colors via `context.palette.<role>`,
  text via `textTheme` (+ `.serif`, `.mono`, `context.bakasText.wordmark`), sizes from
  `tokens.dart`. Night: 22:00–05:00 or system dark. Fonts are bundled.
- **Shared widgets:** `BakasButton`, `BakasIconButton`, `BakasCard`, `BakasSheet`,
  `EmptyState`, `BakasTabBar`, `EmphasizedText`, `BakasSheetPage` (route as a sheet),
  `ProfileSquare` (the user's glowing square), `PromisesCard`, `VoiceNotePlayer`; grid:
  `HabitGrid` (`features/habits/grid/`). New ones get
  goldens via `test/helpers/golden.dart`.
- **Strings:** every key in `app_en.arb` (with `@key` description) and `app_fil.arb`.
- **Code:** `@riverpod` providers, `freezed` models. Generated code (`*.g.dart`,
  `*.freezed.dart`, `lib/l10n/gen/`) is gitignored — regenerate after pulling.
- **Tests:** widget tests use `test/helpers/pump_app.dart` (fake auth, in-memory DB, fixed clock,
  Reduce Motion); read Drift inside `tester.runAsync` — never a
  real Supabase client. Unit, widget (loading/empty/error/data), golden (see **Goldens**),
  integration, Maestro.
- **Motion / perf:** springs 150–600 ms, haptics on meaningful actions, respect Reduce
  Motion; smooth on a ₱8–10k Android, shaders off on low-end.
- **Photos / voice:** `PhotoStore`, `VoiceStore` (`core/media/`) keep private copies; store
  relative paths only.
- **Env:** `--dart-define-from-file=.env` (URL + publishable key); never commit `.env`.

## Git workflow

- Branches: `main` (releases) ← `develop` ← `feature/<milestone>-<short-name>`.
- Conventional Commits: `feat:`, `fix:`, `chore:`, `test:`, `docs:`, `ci:`. Small, logical commits.
- One task per PR into `develop`; CI must pass; Sainty reviews and merges. No attribution (rule 1).
