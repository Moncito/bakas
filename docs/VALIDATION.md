# Validation — M3 checkpoint

PROJECT_PLAN §7 (V and M3): before building M4, run the vertical slice — grid → check-in →
step into a day → time-dial — on a real budget Android phone, show it to 8–10 people in the
target group (students, young professionals, café coworkers), and decide **go / adjust /
stop**. Findings go in this file.

## 1. Builds

Both are **profile** builds: close to release speed (so smoothness is real) and installable
by tapping the APK. Demo mode only works in non-release builds, which is why it isn't
`--release`.

| Build | For | How |
|---|---|---|
| `bakas-demo.apk` | the sessions: opens straight on a year of made-up history, no sign-in, nothing leaves the phone | `flutter build apk --profile --dart-define=BAKAS_DEMO=true` |
| `bakas-dev.apk` | Sainty's own phone: real sign-in, syncs to **bakas-dev** | `flutter build apk --profile --dart-define-from-file=<env with SUPABASE_URL + SUPABASE_PUBLISHABLE_KEY only>` |

Output: `build/app/outputs/flutter-apk/app-profile.apk` (rename after each build).
Install: copy to the phone and open it (allow "install unknown apps" once), or
`adb install -r <file>.apk` with the phone on USB debugging.

Never put the Supabase secret key in the env file used for a build.

Java: the project's Gradle 8.14 runs on Java ≤ 24, but Android Studio 2026.2 bundles Java 25
(the build then fails with only `25.0.4.1` as its error). Use Java 21 once per machine:
`brew install openjdk@21`, then
`flutter config --jdk-dir "$(brew --prefix openjdk@21)/libexec/openjdk.jdk/Contents/Home"`.

## 2. Before the sessions (Sainty, on the budget phone)

Device: ≈2–3 GB RAM, ₱8–10k (PROJECT_PLAN §9). Write down the model and Android version.

- [ ] Scroll the Home grid left and right quickly. Smooth, or does it stutter?
- [ ] Open the time-dial; twist two fingers slowly, then fast. Does it keep up? Do the clicks
      (haptics) feel right, too many, too few?
- [ ] One finger around the dial — does it feel natural?
- [ ] Tap squares on the grid and days in the Memories calendar: how fast does the day open?
- [ ] Check in with a photo (camera and gallery). Any lag?
- [ ] Night (after 10 PM or dark mode): anything hard to read?
- [ ] Switch to Filipino (onboarding language): any copy that sounds off?
- [ ] Airplane mode (no Wi-Fi, no data): does everything still work?

## 3. Session script (10–15 minutes each)

Hand them the phone on **Home** (demo build). Don't explain the app first.

1. **First look (1 min).** "What do you think this is?" — note their exact words.
2. **The grid (1 min).** "What do the squares mean to you?"
3. **Check in (2 min).** "Leave something for today." Watch: do they find the button, the
   photo, the note, the mood? Where do they hesitate?
4. **Step into a day (2 min).** "Tap a bright square from a while ago." Watch their face when
   the day opens.
5. **Memories and the time-dial (3 min).** "Go to Memories and try the round button." Say
   only "twist it" if they're stuck. Watch: do they twist with two fingers, drag with one, or
   tap? Do they smile?
6. **The two questions (PROJECT_PLAN V):**
   - "Would you check in every day for this? Why / why not?"
   - "What would you put in it?"
7. **Anything else?** "What would make you stop using it?"

Rules: write their **exact words**; don't defend the app; don't help unless they're stuck
for 20+ seconds (then note where).

## 4. Findings

### Device check

| Item | Result | Notes |
|---|---|---|
Run on Sainty's iPhone (iOS 26.5), demo build — no Android phone was available. Everything
below worked, cameras included. The budget-Android speed check (PROJECT_PLAN §9) is still
**pending**: borrow a ₱8–10k Android phone before the closed beta (M4 performance pass).

| Item | Result | Notes |
|---|---|---|
| Phone model / Android version | iPhone, iOS 26.5 | budget Android: pending |
| Grid scroll | works | Android speed pending |
| Time-dial (two fingers) | works | |
| Time-dial (one finger) | works | |
| Haptics | works | |
| Day opens | works | |
| Photo check-in | works (camera and gallery) | |
| Night readability | | not reported |
| Filipino copy | | not reported; native-speaker review still open |
| Offline | | not reported |

### Sessions

| # | Who (student / young pro / café coworker) | First words | Every day? (their words) | What they'd put in it | Time-dial reaction | Where they got stuck |
|---|---|---|---|---|---|---|
| 1 | | | | | | |
| 2 | | | | | | |
| 3 | | | | | | |
| 4 | | | | | | |
| 5 | | | | | | |
| 6 | | | | | | |
| 7 | | | | | | |
| 8 | | | | | | |
| 9 | | | | | | |
| 10 | | | | | | |

### Patterns

Sainty's summary (13 Dec 2026); per-person exact words weren't recorded.

- What most people said or did: they loved it and were amazed.
- Surprises: none beyond the next point.
- Asked-for features (not promises): the main note was that it feels unfinished — expected
  for a vertical slice; M4 fills in the rest.

## 5. Decision

- [x] **Go** — continue to M4 (v1 Beta) as planned.
- [ ] **Adjust** — change before M4 (list what, and update PROJECT_PLAN §6):
- [ ] **Stop** — the concept doesn't land; rethink.

Decided by Sainty on: 13 Dec 2026
