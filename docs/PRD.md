# Bakas — Product Requirements (PRD)

> Skeleton pre-filled from PROJECT_PLAN.md. Sections marked **TODO** need Sainty's input.
> Items marked **[DECIDE]** are open (PROJECT_PLAN.md §11).

## 1. Problem

Habit trackers record *that* you showed up, but not *what the day was*. Streaks feel like
chores, and a year of check-ins has no memory value. **TODO:** refine with validation findings
(`docs/VALIDATION.md`).

## 2. Product

**Bakas** (Filipino: *trace, footprint*) — a habit tracker where every day you show up becomes a
memory you can step back into.

- Habits on a **contribution grid**; each square is a day you can open.
- Check-ins can carry a photo, a short Taglish voice note, a place, a mood, a note.
- **Time-dial** (two-finger twist) scrubs through weeks, months, years.
- The grid **wears in** over long use.
- **Ask your past** (AI) over the user's own notes — later.
- **Social:** follow friends, react with a "groove" — v1.1.

Privacy promise: *"Your memories stay on your phone unless you choose to share them."*

## 3. Users

- Philippines first: students, young professionals, café coworkers.
- Many on mid-range / budget Android (₱8–10k), unstable mobile data.
- **TODO:** personas from validation.

## 4. Core loop

1. Get a gentle daily reminder.
2. Check in (photo or one line) → today's square lights up (animation + haptic).
3. Step back into past days via the grid and time-dial.
4. (v1.1) See friends' grids grow; send a groove.

Day one: first check-in within 60 seconds of sign-up so square #1 lights up during onboarding.

## 5. MVP scope

### v1 (first beta) — Must
- Auth (email + Google; Apple on iOS) and fast onboarding
- Create / edit habits; daily check-in with photo + note
- Contribution grid + streaks
- Step-into-a-day view; time-dial scrub
- Day / night (ambient) theme
- Offline-first check-ins with sync; low-data mode
- Account + data deletion; privacy policy

### v1.1 — Should
- Social: follows, feed, groove reaction, communities (+ moderation)
- Voice notes (Taglish)
- Real light / weather on past days; wear-in effect
- Push reminders; home-screen widget

### Later
Ask-your-past AI, Bakas Wrapped, barkada challenges, Pro tier, printed yearbook — see
PROJECT_PLAN.md §13.

**[DECIDE]** Confirm v1 vs v1.1 cut (§11.8). Gallery import: decided yes (Dec 2026, PROJECT_PLAN §6.1).

## 6. Requirements by area

| Area | Screens (design artboards) | Milestone |
|---|---|---|
| Get started | Splash, Welcome, EmailEntry, EmailCode, Username, FirstHabit, FirstSquare, Permissions | M1–M2 |
| Daily loop | Home, EmptyHome, CheckIn, Camera, VoiceRecord, CheckInDone, ErrorState, StreakBroken | M2 (Voice → M5) |
| Habits | HabitDetail, CreateHabit, EditHabit | M2 |
| Memories | Memories, EmptyMemories, Day, TimeDial, Night | M3 |
| You | Profile, EditProfile, Settings, DeleteAccount | M1 / M4 |
| System states | Offline, Skeleton | M2 / M4 |
| Friends (v1.1) | Feed, EmptyFeed, FriendProfile | M5 |

**TODO:** Given / When / Then acceptance criteria per feature (→ `docs/TEST_PLAN.md`).

## 7. Philippines-first

- English + Filipino/Taglish copy from v1; tone casual, warm, a little playful.
- Low-data mode default ON on mobile data; originals upload on Wi-Fi only.
- Never block the UI on the network.

## 8. Trust, safety & compliance

- In-app account deletion (Supabase data + storage + local Drift).
- Data export (JSON + photos zip) — RA 10173.
- Privacy policy + terms; permission explainers before OS prompts.
- v1.1 UGC: report, block, hide, moderation queue, community guidelines.
- Shared locations rounded to ≈1 km.

## 9. Success metrics

Funnel (PostHog): sign-up → first check-in → day-1 / day-7 / day-30 retention; check-ins per
user per week. **TODO:** targets after validation.

Retention moments: Day 1 first square, daily reminder, Day 7 week strip, Day 30 recap,
"On this day", missed days never shamed (streak freeze — **[DECIDE]** 1 per month?).

## 10. Business model

Free core. **Bakas Pro** later (unlimited habits, AI, themes, encrypted backup, Wrapped).
Printed yearbook later. **[DECIDE]** price point after validation.

## 11. Non-goals (v1)

- Web version, smartwatch, AI features, communities, paid tier.
- **TODO:** confirm.

## 12. Open decisions

See PROJECT_PLAN.md §11.
