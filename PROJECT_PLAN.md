# Bakas — Project Plan (Flutter)

> **For Claude Code:** Read this whole file before doing anything. It is the source of truth for
> product scope, design, stack, and process. Your first task is **Milestone 0** (below).
> If something here conflicts with a request in chat, ask before proceeding.
> Items marked **[DECIDE]** are not final — ask Sainty before building anything that depends on them.

---

## 1. Product summary

**Bakas** (Filipino: *trace, footprint*) is a habit tracker where every day you show up becomes a
memory you can step back into.

- You build habits on a **contribution grid** (from the original Groove app).
- Each check-in can carry a **photo, a short voice note (Taglish), a place, a mood, a note**.
- Every grid square is a **day you can open**: your moments, with that day's real light and weather.
- A **time-dial gesture** (two-finger twist) scrubs through weeks, months, years.
- The grid **wears in** visually over long use.
- **Ask your past** (AI): "When did I stop running last year, and why?" — answered from the user's own notes.
- **Social:** follow friends, see their grids grow, react with a "groove".

**Market:** Philippines first. Many users on mid-range / budget Android, unstable data.
→ Must work **offline-first** and run smoothly on a ₱8–10k Android phone.

**Origin:** Ported and evolved from Groove (React Native / Expo):
https://github.com/Moncito/groove — reuse its Supabase schema, RLS, edge function, and design tokens.

---

## 2. Ground rules for Claude Code

1. **Git commits:** never add `Co-Authored-By` lines or any Claude / Claude Code attribution
   to commits or PRs. Sainty is the only author.
2. **Never touch the production Supabase project.** Use the dev project only.
3. Work **one milestone task at a time**. After each task: format → analyze → test → report.
4. Don't add a dependency that isn't in §4 without asking.
5. Every feature ships with tests (see §9). No task is "done" with failing analyze or tests.
6. Keep UI faithful to the design system (§3). No hard-coded colors, sizes or fonts in widgets —
   always use theme tokens.
7. When unsure about product behavior, ask — don't invent features.
8. No hard-coded user-facing strings — everything goes through ARB localization files (`en`, `fil`).
9. Never block the UI on the network; every screen must work offline or show a friendly offline state.
10. Stay inside the current milestone's scope (§6, §7). Roadmap items (§13) are context, not tasks.
11. **No ORM (no Prisma, no Drizzle).** The app talks to Supabase via `supabase_flutter` + RLS.
    Schema changes are SQL files in `supabase/migrations/` (Supabase CLI) — the single source of truth.
12. Build screens to match the design reference in §2A. If a screen or state isn't designed, ask
    before inventing one.

---

## 2A. Design reference (source of truth for UI)

**Design canvas (Claude Design):** https://claude.ai/artifact/WUkjQn84kJ5YmrCV2RLPSQ
- Page **"v1 Prototype"** — 35 clickable screens + the **Motion spec** board. Play from `Splash` or `Welcome`.
- Page **"Concepts & brand"** — design tokens board, logo & app icon concepts.

> The canvas is private to Sainty's account, so Claude Code may not be able to open it.
> **Sainty:** export each screen (Share › Export) as PNG into `docs/design/screens/` using the
> names below, and the Motion spec + Tokens boards into `docs/design/`. Claude Code reads those files.

| Area | Screens (artboard names) | Milestone |
|---|---|---|
| Get started | Splash, Welcome, EmailEntry, EmailCode, Username, FirstHabit, FirstSquare, Permissions | M1–M2 |
| Daily loop | Home, EmptyHome, CheckIn, Camera, VoiceRecord, CheckInDone, ErrorState, StreakBroken | M2 (Voice → M5) |
| Habits | HabitDetail, CreateHabit, EditHabit | M2 |
| Memories | Memories, EmptyMemories, Day, TimeDial, Night | M3 |
| You | Profile, EditProfile, Settings, DeleteAccount | M1 / M4 |
| System states | Offline, Skeleton | M2 / M4 |
| Friends (v1.1) | Feed, EmptyFeed, FriendProfile | M5 |
| Motion | Motion spec board — 8 animations with timing, haptics, Flutter approach | M2–M5 |

Design decisions shown in the prototype (treat as current direction unless changed in §11):
- Fonts: Inter (UI), Instrument Serif (memories/titles), Space Mono (dates, numbers).
- Grid uses the amber "light" scale; per-habit colors for habit-level grids.
- Profile = "your year glowing" (grid hero, breathing square avatar, stats as sentences,
  chapters, pinned days, share card). Friend profile adds **side-by-side "sabay days"** and a
  once-a-day "send a glow" nudge.
- Missed day: kind copy + streak freeze (prototype assumes **1 per month**) or start fresh.
- App icon direction: concept **01 "The lit square"** (final vector artwork still needed).

---

## 3. Design system

Base: Groove's warm, paper-like design (it already fits a memory/journal app).
Changes below are **proposals** — **[DECIDE]** confirm before Milestone 1 theme work.

### 3.1 Color — Day (default)

| Token | Hex | Use |
|---|---|---|
| background | `#F7F4EF` | App background (warm paper) |
| surface | `#EEE9E1` | Cards, sheets |
| surfaceRaised | `#FFFFFF` | Elevated cards |
| ink | `#111008` | Primary text |
| inkSecondary | `#6B6558` | Secondary text |
| inkTertiary | `#A89F93` | Tertiary text, hints |
| border | `#E0D9CF` | Dividers, outlines |
| accent | `#E8472A` | Primary actions, "groove" reaction |
| accentSoft | `#FDE8E4` | Accent backgrounds |

### 3.2 Grid — "light" scale (proposal, replaces Groove's GitHub green)

Squares glow like lit windows instead of copying GitHub's green.

| Token | Hex |
|---|---|
| gridEmpty | `#DDD8D0` |
| glow1 | `#F3DDB5` |
| glow2 | `#EDB868` |
| glow3 | `#E0892F` |
| glow4 | `#B4531B` |

Per-habit colors (Groove's `DEFAULT_HABIT_COLORS`) remain available as an option.

### 3.3 Color — Night (ambient mode, roughly 10 PM–5 AM or system dark)

| Token | Hex |
|---|---|
| background | `#12110D` |
| surface | `#1C1A15` |
| surfaceRaised | `#26231C` |
| ink | `#F7F4EF` |
| inkSecondary | `#A89F93` |
| inkTertiary | `#6B6558` |
| border | `#2E2A22` |
| accent | `#F0603F` |

### 3.4 Typography

| Role | Font | Notes |
|---|---|---|
| UI / body | **Inter** | From Groove. Clean, readable, great Taglish coverage |
| Memory headings, day titles | **Instrument Serif** (proposal) **[DECIDE]** | Adds the journal / emotional feel Inter lacks. Alternative: Fraunces |
| Dates, times, streak numbers | **Space Mono** | From Groove. Timestamp feel, fits the "time machine" |

Type scale (from Groove `theme/tokens.ts`): display 72 / displaySm 48 / h1 48 / h1Sm 36 /
h2 28 / h2Sm 24 / bodyLg 16 / body 15 / label 13 / labelSm 12 / caption 11.
Letter spacing: display -1.5, h1 -1, h2 -0.5, label 0.5, caption 0.2.

Use `google_fonts` during development; **bundle the fonts as assets before release** (offline).

### 3.5 Motion & feel principles

Full spec: **Motion spec** board on the design canvas (§2A) — follow it for timing, easing and haptics.


- Motion is physical: springs, not linear tweens. Nothing faster than 150 ms or slower than 600 ms
  except the time-dial scrub (follows the finger 1:1).
- Every meaningful action has a haptic: check-in = success pattern; scrubbing past a month = light tick.
- Respect "Reduce motion" accessibility setting — fall back to fades.
- Performance beats effects: on low-end devices, disable shaders and keep the grid static-lit.

---

## 4. Tech stack

| Layer | Choice |
|---|---|
| Framework | Flutter (stable channel), Dart 3, Impeller |
| State / async data | `flutter_riverpod` (+ `riverpod_generator`) |
| Navigation | `go_router` |
| Backend | Supabase via `supabase_flutter` |
| Local DB / offline | `drift` (SQLite); `connectivity_plus` (Wi-Fi vs mobile data, low-data mode) — approved Dec 2026 |
| Models | `freezed` + `json_serializable` |
| Grid rendering | `CustomPainter` |
| Effects | Fragment shaders (GLSL) for glow / light / wear-in |
| Animation | Built-in animation APIs + `flutter_animate` |
| Media | `image_picker`, `cached_network_image`; `exif` (capture dates of picked photos, gallery import) — approved Dec 2026 |
| Data export | `archive` (zip), `share_plus` (share sheet) — approved Dec 2026 for M4 export |
| Links | `url_launcher` (Privacy / Terms pages, the app's Settings page) — approved Dec 2026 |
| Audio | `record` (voice notes), `just_audio` (playback) |
| Home-screen widget | `home_widget` (shares data with the native widgets and refreshes them) — approved Dec 2026 |
| Location | `geolocator` · `geocoding` (place names from the phone's own lookup; added Dec 2026) |
| Haptics | `HapticFeedback`; platform channel for custom patterns (Core Haptics / Android vibrator) — later |
| Notifications | `flutter_local_notifications` (+ its `timezone` package for scheduling) + Firebase Cloud Messaging |
| Monitoring | `sentry_flutter`, `posthog_flutter` |
| Lints | `very_good_analysis` |
| Tests | `flutter_test`, `mocktail`, `alchemist` (goldens), `integration_test`, Maestro (E2E) |

**AI layer (Milestone 5):**
- Speech-to-text for Taglish voice notes: cloud via Supabase Edge Function first; on-device later where supported.
- "Ask your past": pgvector embeddings in Supabase for shared data; on-device search for private notes **[DECIDE]**.
- LLM calls only from Edge Functions — **never ship API keys in the app**.

---

## 5. Architecture

### 5.1 Data ownership — private vs shared ✅ decided Dec 2026

| Data | Where | Visible to |
|---|---|---|
| Habits, check-in dates, streaks, grid | Drift + Supabase | User; followers, while "Friends can see my grid" is on (default on) |
| Profile (username, name, square light) | Supabase | Every signed-in user (so people can be found) |
| Photos the user chooses to post | Supabase Storage | Friends / community |
| Personal notes, voice memos, mood | **Drift only (on device)** | Only the user |
| Optional encrypted backup of private data | Later | Only the user |

Privacy promise: *"Your memories stay on your phone unless you choose to share them."*

Following (decided Dec 2026): one-way, no approval. Followers see a user's habit names, check-in
days and grid (RLS: `private.can_see_grid`); turning "Friends can see my grid" off hides it from
everyone. Sync only ever pulls the user's own rows.

Feed (decided Dec 2026): a post is a check-in photo the user chose to share — a "Share this photo
with friends" switch on the check-in sheet, shown only with a photo and off by default. It goes
to the private `shared-photos` bucket and reaches the same people who can see the grid (so a
private grid hides posts too); undoing the check-in takes it back (below). Followers react with a
groove. "Save" waits for a design; report / block (the card's ⋯) comes with its own task.

Taking back a shared photo (decided Jan 2027): ⋯ › "Stop sharing" on the day's photo, or Settings ›
"Photos you've shared" (online; also reaches photos shared from an earlier phone). Asked once, it
deletes the post, its grooves and community shares, and the photo in Storage; the check-in, streak
and the photo on the phone stay. Undoing the check-in or deleting the habit does the same. Queued on
the phone (`photo_removals`), so it works offline and finishes on the next sync. Open reports outlive
the post (reason and author, never the photo) until reviewed.

Communities (decided Dec 2026): public groups about one kind of habit. We seed the list (migration
`…_create_communities`); users only join and leave, and only member counts show, never who
joined. Friends gets a "Following · Communities" switch. With "Share this photo with friends" on,
the check-in sheet offers "Also share to" the communities the user joined; members then see the
post (and that habit's check-in days, for "DAY n" and the strip) even without following, while the
author is still a member, their grid is shared and neither blocked the other. Hide, report,
auto-hide and grooves work as in the feed. Starter list and copy are placeholders until Sainty
sends the real ones.

Voice notes (decided Dec 2026): one per check-in, up to 60 seconds (recording stops by itself),
AAC mono under `voice/` in the app's private folder; path, length and waveform sit on the check-in
in Drift and never sync. They play on the check-in sheet before saving and on the Day screen, and
go into the data export. The first time, an explainer in the Permissions layout comes before the
system microphone prompt. VoiceRecord's live transcript card waits for M6 (transcription).

Day context (decided Dec 2026): place, weather and sunset come only from a tap on "Place" on the
check-in sheet, never automatically; the first tap shows an explainer before the system prompt.
The place (rounded to ≈1 km), its name and its weather sit on the check-in in Drift, never sync
and go into the data export. The name comes from the phone's own lookup (Apple / Google). The
weather comes from Open-Meteo's free API, which gets the area rounded to ≈11 km and the hour,
nothing else; offline check-ins fill in later (up to 60 days). Sunset is worked out on the phone.
Open-Meteo's licence needs its linked credit next to the weather. **Its free tier is
non-commercial only: get a paid plan before launching Pro or ads.**

Real light (decided Dec 2026): the Day screen's background gets the light the day had, falling
from the top and fading into the usual background: morning, midday, around sunset or night, from
the last check-in's time and the real sunset (6 PM without a place), dulled by clouds, with faint
streaks in rain. It stands still and fades in once. `shaders/day_light.frag` draws it one time
into a picture; a phone that can't run it gets a gradient in the same colors. Empty days stay
plain. The grid's wear-in waits for a design, after launch.

Home-screen widget (decided Dec 2026): small and medium, native (SwiftUI in `ios/BakasWidget`,
iOS 17+; `BakasWidgetProvider.kt`). It shows the last weeks of the grid, today outlined, and the
streak; medium adds "2 of 3 done today". No habit names, notes, photos or moods, as anyone who sees
the screen sees it. A tap opens Today (not over an open check-in); checking in from the widget is a
later roadmap item. The app works out the next 31 days in Dart and shares them on the phone only
(App Group `group.com.blacksaint.bakas` on iOS), so the widget moves on at midnight while Bakas is
closed; Android may take up to an hour. Signing out empties it. `home_widget` needs iOS 14 (push
has since raised the app's minimum to 15).

Push (decided Dec 2026): two notifications, both things people do toward you: "Ana grooved your
photo" (later grooves on that photo update it: "Ana and 2 others…") and "Ana started following
you". Each person tells you once per photo or follow. Not for friends' new photos. The phone's
permission prompt appears once, on Today after the first photo shared with friends; Settings ›
"Friends' activity" turns it on or off. No sound from 10 PM to 7 AM where the phone is. They carry
the person's name and nothing about habits, notes, moods or photos. A database trigger calls the
`push` Edge Function, which sends through Firebase; `push_devices` holds each phone's Firebase
Installation ID, language and UTC offset. Nothing shows while Bakas is open. **Android only until
Sainty joins the paid Apple Developer Program**; then iOS needs the push entitlement, an APNs key in
Firebase and `GoogleService-Info.plist`. The privacy policy must mention Google (and Apple).

"On this day" (decided Dec 2026): the Memories card looks back to any past year, then a month, then a
week. Notifications, made on the phone (offline, both platforms), bring back the same date in a past
year, or last month if that day has a photo or note (at most one of those a week); never last week,
and never a day marked Rough. They come at 9 AM and never say what was left ("A year ago today, you
left a bakas. Step back in."); a tap opens the day. Off until turned on: offered once, back in
Memories after a day is first opened from the card, and in Settings › "On this day". Scheduled 30 days
ahead and refreshed whenever Bakas opens. No card on Today (not designed).

### 5.2 Offline-first sync

- All writes go to Drift first, then a sync queue pushes to Supabase when online.
- Conflict rule: last-write-wins per row using `updated_at`; check-ins are unique per (habit_id, date).
- UI always reads from Drift (fast, offline); Riverpod streams Drift queries.

### 5.3 Folder structure (feature-first)

```
lib/
  main.dart
  app.dart                     # MaterialApp.router, theme, providers
  core/
    theme/                     # tokens.dart, app_theme.dart (day/night), typography.dart
    router/                    # go_router config
    supabase/                  # client init, env
    db/                        # drift database, tables, daos
    sync/                      # sync queue
    utils/                     # dates, streak math (port lib/streak.ts, lib/dates.ts, lib/grid.ts)
  features/
    auth/                      # sign-in, sign-up, onboarding, OAuth callback
    habits/                    # habit list, create habit, habit detail, check-in
      grid/                    # HabitGridPainter, grid data
    memories/                  # step-into-a-day, time-dial, real light
    community/                 # feed, follows, reactions, communities
    profile/                   # profile, public @username page
    ai/                        # voice transcription, ask-your-past
  shared/widgets/              # buttons, cards, sheets, empty states
test/                          # mirrors lib/
integration_test/
maestro/                       # E2E flows (.yaml)
docs/                          # PRD.md, TRD.md, design/ (mockups)
shaders/                       # .frag files
```

Each feature: `data/` (repositories, DTOs) → `domain/` (models, logic) → `presentation/` (screens, widgets, providers).

### 5.4 Database

Start from Groove's `supabase/schema.sql` and `supabase/rls.sql`:
tables `users`, `habits`, `check_ins`, `follows`, `communities`, `community_members`, `reactions`,
plus edge function `calculate-streaks`.

Additions (draft):
- `check_ins.updated_at timestamptz` (sync)
- `check_ins.mood smallint` (only if user shares it)
- ~~`day_context`~~ — place and weather are on-device only, columns on the Drift check-in (§5.1)
- `memory_embeddings` (pgvector) — Milestone 5 only

Keep all schema changes as SQL migrations in `supabase/migrations/` (Supabase CLI). **No ORM** — see §2 rule 11.

---

## 6. MVP scope

Principle: **prove the wow moment (grid → step into a day → time-dial) works on a cheap phone
before building everything around it.** Scope is cut hard on purpose.

**v1 (first beta) — Must:**
- Auth (email + Google; Apple on iOS) and a fast onboarding (see §6.1)
- Create / edit habits, daily check-in with photo + note
- Contribution grid + streaks
- Step-into-a-day view, time-dial scrub
- Day / night (ambient) theme
- Offline-first check-ins with sync, low-data mode (§6.3)
- Account + data deletion, privacy policy (§6.2)

**v1.1 — Should:**
- Social: follows, feed, groove reaction, communities (+ moderation, §6.2)
- Voice notes (Taglish)
- Real light / weather on past days, wear-in effect
- Push reminders, home-screen widget

**Later — see Roadmap (§13):** Ask-your-past AI, Bakas Wrapped, barkada challenges, pro tier,
printed yearbook, custom haptic language, phone-to-phone interactions, web version.

### 6.1 Day-one experience (solve the empty grid)

A brand-new grid is the least magical moment of the app. Design against it:
- **First check-in within 60 seconds** of sign-up: onboarding ends by asking for today's first
  moment (photo or one line), so square #1 lights up with an animation + haptic.
- **Optional gallery import:** with permission, offer to pull past photos by date so the grid has
  history on day one. Imported days use a distinct "memory" style (not counted as habit check-ins,
  so streaks stay honest). ✅ Decided Dec 2026: yes. Only photos the user picks (system picker, no
  gallery permission), placed by their EXIF capture date; private, never synced. They show on the
  Memories calendar (amber outline when the day has no check-in) and the Day screen, never on habit
  grids or streaks. Offered once after a check-in, and from Settings and an empty Memories.
- Empty states everywhere must show what the screen *will* look like, not just "Nothing here".

### 6.2 Trust, safety & compliance (required for store approval)

- **Account deletion in-app** (Apple + Google requirement) that deletes Supabase data and storage,
  and clears local Drift data. Confirm screen explains what is deleted.
- **Data export** (JSON + photos zip) — user's right under the Data Privacy Act (RA 10173).
- **Privacy policy + terms** before any public release; clear permission explanations
  (camera, photos, location, microphone) shown before the OS prompt.
- **User-generated content (v1.1 social):** report post, block user, hide content, basic
  moderation queue (Supabase table + admin view), and community guidelines. Required by both stores
  for apps with UGC.
  Decided Dec 2026: a post's ⋯ opens Hide (just for you), Report (spam, sexual content,
  harassment or hate, violence or self-harm, something else — also hides it for you) and Block.
  Blocking removes follows both ways; neither can follow or see the other, and the blocked person
  can't find the blocker; Settings › Blocked people undoes it (also offered on FriendProfile).
  3 reports from different people hide a post until reviewed; moderators work from
  `private.moderation_queue` in the Supabase dashboard (no in-app admin). Community guidelines are
  an in-app screen (Settings and the report sheet).
- Location is stored rounded (≈1 km) for shared posts; exact location stays private.

### 6.3 Philippines-first details

- **Low-data mode** (default ON for mobile data): compress photos before upload (max ~1600 px,
  ~70% JPEG / WebP), upload originals only on Wi-Fi, defer sync of large media to Wi-Fi.
  Decided Dec 2026: photos are always saved small, so the Settings › DATA "Low-data mode" switch
  (on by default) means shared photos upload only on Wi-Fi; `connectivity_plus` tells Wi-Fi from
  mobile data. After a shared check-in, a real upload failure (not waiting for Wi-Fi on purpose)
  opens the "Upload failed" screen: Wait for Wi-Fi, or Retry now (uploads on mobile data too).
- **Language:** English + Filipino/Taglish copy from v1 (use Flutter `intl` / ARB files from M1 —
  no hard-coded strings). Tone: casual, warm, a little playful.
- Test on a budget Android phone every milestone (see §9).
- Handle flaky connectivity gracefully: never block the UI on the network.

### 6.4 Retention plan (why users come back)

| Moment | Mechanism |
|---|---|
| Day 1 | First square lights up during onboarding; tomorrow's reminder is set together |
| Daily | One gentle reminder at a user-chosen time; nightly "How was today?" in ambient mode |
| Day 7 | First "week strip" reveal — the week glows as one piece |
| Day 30 | "Your first month" mini recap, shareable |
| Ongoing | "On this day" resurfacing, friends' reactions (v1.1), home-screen widget (v1.1) |
| Missed days | Never shame. Offer a "streak freeze" or "start again" — friendly copy |

Track with PostHog: sign-up → first check-in → day-1 / day-7 / day-30 retention, check-ins per user per week.

### 6.5 Business model (rough, design for it early)

- **Free:** core habits, grid, check-ins, memories, social.
- **Bakas Pro (later):** unlimited habits, Ask-your-past AI, premium themes / grid styles,
  encrypted cloud backup, full Bakas Wrapped. Local payment options (GCash / Maya via store billing
  where possible). **[DECIDE]** price point after validation.
- **Printed yearbook (later):** one year of bakas as a physical photo book — one-time purchase,
  meaningful gift.
- Keep `users.is_pro` (already in Groove schema) as the entitlement flag.

---

## 7. Milestones

Each task needs acceptance criteria written as Given / When / Then before coding.

### V — Validation (in parallel with M0, done by Sainty)
- [ ] Mockup (or video prototype) of the grid → step-into-a-day → time-dial flow
- [ ] Show it to 8–10 people in the target group (students, young professionals, café coworkers)
- [ ] Ask: "Would you check in every day for this? What would you put in it?" — note exact words
- [ ] Write findings into `docs/VALIDATION.md`; adjust §6 scope if needed

### M0 — Setup (first task for Claude Code)
- [ ] `flutter create` in this folder — org/bundle id **[DECIDE]**, platforms: android, ios
- [ ] Add dependencies from §4 (core only: riverpod, go_router, supabase_flutter, drift, freezed, very_good_analysis, test libs)
- [ ] Create folder structure (§5.3)
- [ ] Write a concise `CLAUDE.md` from this plan: commands, conventions, ground rules (§2)
- [ ] Copy this plan's decisions into `docs/PRD.md` and `docs/TRD.md` skeletons
- [ ] `.env` handling via `--dart-define-from-file` (never commit secrets); add `.env.example`
- [ ] GitHub Actions CI: format check → analyze → test
- [ ] Verify: app runs on Android emulator and iOS simulator showing a placeholder screen

### M1 — Foundation
- [ ] Theme: tokens, day/night `ThemeData`, typography, ambient night switching
- [ ] Localization setup (`intl`, ARB files: `en`, `fil`) — all strings via ARB from day one
- [ ] Router with all routes stubbed
- [ ] Supabase init + auth (email, Google; Apple on iOS) + username onboarding
- [ ] Drift database + first tables
- [ ] Shared widgets (buttons, cards, sheets, empty states) + golden tests for each

### M2 — Habits & grid
- [ ] Port grid math (`lib/grid.ts`, `lib/streak.ts`, `lib/dates.ts`) with unit tests copied from behavior
- [ ] `HabitGridPainter` (53 weeks × 7 days), tap-to-select day, haptic on tap
- [ ] Create / edit habit (name, icon, color, daily/custom days)
- [ ] Check-in with photo + note; offline queue + sync; photo compression (low-data mode)
- [ ] Streak display; 60 fps grid scroll on low-end device profile
- [ ] Onboarding "first check-in in 60 seconds" (§6.1)

### M3 — Memories → ✅ VERTICAL SLICE CHECKPOINT
- [ ] Step-into-a-day screen (photos, notes, place, mood)
- [ ] Time-dial gesture (two-finger rotate) scrubbing the grid
- [ ] **Checkpoint:** run on a real budget Android phone, show to validation group.
      Go / adjust / stop decision before continuing.

### M4 — v1 Beta
- [ ] Account deletion + data export (§6.2)
- [ ] Permission explainer screens, privacy policy + terms links
- ~~Low-data mode setting + Wi-Fi-only media sync (§6.3)~~ → moved to M5 (Dec 2026): nothing
  large uploads until sharing; photos are already always saved small (1600 px, 70 %).
- [ ] Optional gallery import (§6.1) — decided Dec 2026, see §6.1
- [ ] Daily reminder + nightly "How was today?" (local notifications)
- [ ] Analytics events + retention funnel (§6.4), Sentry
- [ ] Performance pass on budget Android; accessibility pass (text scale, screen reader labels, reduce motion)
- [ ] Play Console internal testing + TestFlight → closed beta — steps in `docs/BETA.md`.
  Decided Jan 2027: testers use a new `bakas-prod` set up by Sainty; phone backups (Google,
  iCloud) leave Bakas out, so private memories really never leave the phone

### M5 — v1.1 Social & richness
- [ ] Follow / unfollow, public profile `/@username`
- [ ] Feed of friends' shared check-ins; groove reaction (decided Dec 2026, §5.1); save — waits for a design
- [ ] Take back a shared photo — decided Jan 2027, see §5.1
- [ ] Low-data mode setting + Wi-Fi-only upload of shared photos (§6.3) — from M4
- [ ] Report / block / hide + moderation queue + community guidelines (§6.2)
- [ ] Communities (join, feed) — decided Dec 2026, see §5.1
- [ ] Voice notes (record / play), private storage — decided Dec 2026, see §5.1
- [ ] Day context: sunset computed locally, place, weather via API — decided Dec 2026, see §5.1
- [ ] Real-light background with low-end fallback — decided Dec 2026, see §5.1 (wear-in deferred)
- [ ] Home-screen widget showing the grid (Android + iOS) — decided Dec 2026, see §5.1
- [ ] Push notifications via FCM — decided Dec 2026, see §5.1 (iPhone waits for the paid Apple account)

### M6 — v2 AI & growth
- [ ] Voice → Taglish transcript (Edge Function)
- [ ] Ask-your-past (embeddings + LLM via Edge Function), with privacy rules from §5.1
- [ ] "On this day" resurfacing — decided Dec 2026, see §5.1
- [ ] Bakas Wrapped (year-in-review, shareable to IG / TikTok)
- [ ] Bakas Pro entitlement + store billing

---

## 8. SDLC & process

- **Branches:** `main` (releases) ← `develop` ← `feature/<milestone>-<short-name>`
- **Commits:** Conventional Commits (`feat:`, `fix:`, `chore:`, `test:`, `docs:`). No Claude attribution.
- **PRs:** one task per PR, CI must pass, Sainty reviews/merges.
- **Environments:** Supabase `bakas-dev` and `bakas-prod` (separate projects). Claude Code uses dev only.
- **Versioning:** semver in `pubspec.yaml`; build number auto-incremented in CI later.
- **Sprints:** 1–2 weeks, one milestone (or part) per sprint.

---

## 9. Testing & verification (how Claude Code checks its own work)

Run after every task, in this order:

```bash
dart format --set-exit-if-changed .
flutter analyze
flutter test
flutter test --update-goldens   # only when a UI change is intended — say so in the report
```

Levels:
- **Unit:** grid math, streaks, dates, sync logic, repositories (mock Supabase with `mocktail`).
- **Widget:** each screen's states — loading, empty, error, data.
- **Golden:** shared widgets and key screens, day + night themes, small + large text scale.
- **Integration (`integration_test`):** sign-in → create habit → check-in → grid updates.
- **E2E (Maestro):** flows in `maestro/` run on the Android emulator, with screenshots for review.
- **Visual check:** `adb exec-out screencap -p > shot.png` (Android) or
  `xcrun simctl io booted screenshot shot.png` (iOS) after UI tasks.

Things only a human can verify (Sainty, on real phones): haptic feel, time-dial smoothness,
shader look, performance on a real budget Android phone.

**Device matrix:** 1 budget Android (≈2–3 GB RAM), 1 mid-range Android, 1 iPhone.

---

## 10. Tooling setup (Sainty does this once)

- Flutter SDK (already at `~/flutter`), Xcode + CocoaPods, Android Studio + an emulator
  (Pixel profile + a low-RAM profile), Maestro CLI.
- Claude Code MCP servers:
  - **Dart & Flutter MCP server** (official, `dart mcp-server`) — analyze, tests, hot reload, widget tree, runtime errors.
  - **Supabase MCP** — pointed at **bakas-dev only**.
  - Maestro MCP (optional) — drive E2E flows.
- Claude Code settings: allow `flutter`, `dart`, `adb`, `xcrun simctl`, `maestro` commands.
- Hook (optional): run `dart format` + `flutter analyze` on changed files after edits.
- Accounts: GitHub, Supabase (dev + prod), Firebase (FCM), Sentry, PostHog.
  Later: Google Play Console, Apple Developer Program.

---

## 11. Open decisions [DECIDE]

1. ~~Final name~~ ✅ **Bakas** (decided). Groove lives on as the name of the reaction. Still to do: check Play Store / App Store / IPOPHL for conflicts.
2. Bundle id / org (e.g. under Black Saint Directory?).
3. Serif font for memories: Instrument Serif vs Fraunces vs none.
4. Grid palette: new "light" scale vs Groove green vs per-habit colors only.
5. ~~Private vs shared split (§5.1)~~ ✅ Confirmed Dec 2026, with one-way follows — see §5.1.
6. ✅ **Supabase confirmed** as the backend, no ORM. Still open: reuse the Groove Supabase project or start fresh `bakas-dev` / `bakas-prod` (recommended: fresh).
7. Team roles and who reviews PRs.
8. MVP scope cut (§6) — confirm v1 vs v1.1.
9. ~~Gallery import on day one (§6.1)~~ ✅ Yes (Dec 2026) — how it works is in §6.1.
10. Business model and Pro price point (§6.5) — after validation.
11. Streak rules: prototype assumes 1 streak freeze per month — confirm.
12. App icon: concept 01 "The lit square" recommended — confirm, then commission/produce final vector artwork.
13. Fonts and grid palette shown in the prototype (§2A) — confirm (closes items 3 and 4).

---

## 12. Documents to produce (before / during M0–M1)

- `docs/PRD.md` — problem, users, core loop, MVP scope, metrics, non-goals
- `docs/TRD.md` — architecture, data model, sync, security/RLS, performance budgets, AI pipeline
- `docs/design/` — user flows, wireframes, key screen mockups, motion spec
- `docs/TEST_PLAN.md` — acceptance criteria per feature, device matrix
- `docs/VALIDATION.md` — user conversations and findings (§7 V)
- `docs/RETENTION.md` — retention mechanics and metrics (§6.4)
- `docs/PRIVACY.md` — privacy policy draft, data inventory, deletion/export flows (§6.2)
- `docs/COMMUNITY_GUIDELINES.md` — before social ships (v1.1)

---

## 13. Product roadmap (future capabilities)

**Near term (v1.x) — high impact, realistic**
- Home-screen widget showing your grid (habit trigger every unlock)
- "On this day" memories resurfacing
- **Barkada challenges:** shared habits with friends ("30 days of gym, sabay-sabay") with a shared grid
- Lock-screen / notification-action check-in without opening the app

**Mid term (v2) — AI and growth**
- **Ask your past:** AI over the user's own memories
- Taglish voice notes with transcription
- **Bakas Wrapped:** beautiful, shareable year-in-review — built-in marketing engine
- Encrypted backup of private memories
- Bakas Pro subscription

**Long term — the "out of this world" layer**
- Printed yearbook (physical photo book of a year of bakas)
- Smartwatch check-ins (Wear OS / watchOS)
- Custom haptic language
- Phone-to-phone sharing (put phones together to share a grid or memory)
- On-device AI for fully private Ask-your-past on supported phones

---

## 14. Next 2 weeks (how to proceed)

1. **This weekend (Sainty):** answer the [DECIDE] items in §11, at least 1–6.
2. **Week 1:**
   - Claude Code: **M0** (project setup, `CLAUDE.md`, CI, docs skeletons).
   - Sainty: validation conversations (§7 V) using a mockup of the core flow.
3. **Week 2:** build the **vertical slice** — grid + check-in + step-into-a-day + time-dial —
   on a real budget Android phone (subset of M1–M3, theme and auth can be minimal).
4. **Show it to people.** If their faces light up when they twist the dial, continue into the
   full M1–M4 build. If not, adjust the concept before investing more.

Mindset: *prove the wow moment works on a cheap phone before building everything around it.*
