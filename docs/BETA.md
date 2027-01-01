# Beta checklist

What Sainty does to get Bakas to testers, in order. Claude Code never touches `bakas-prod`, and
passwords and private keys never go in the project, a chat or a screenshot.

**Start small:** Play *internal testing* and TestFlight *internal testing* take up to 100 people each
and skip the full store review. Do steps 1–7, try it yourself for a few days, then invite people.

## 1. A domain (needed first)

Without one, sign-in codes only reach the email your Resend account was made with, so **no tester
can sign in**.

- [ ] Buy a domain.
- [ ] Resend → Domains → add it, and copy the DNS records to where you bought it. Wait for
      "Verified".

## 2. Store accounts

- [ ] **Google Play Console** (one-time fee): play.google.com/console. Identity checks can take
      days. Create the app: name Bakas, package `com.blacksaint.bakas`, free.
- [ ] **Apple Developer Program** (yearly fee): developer.apple.com/programs. Then App Store Connect
      → new app, bundle ID `com.blacksaint.bakas`.

If you sign up as an organization called Black Saint, both ask for business papers and a D-U-N-S
number. A personal account is faster, but shows your own name as the seller, and a new personal Play account
must run a closed test with 12 testers for 14 days in a row before the public launch.

## 3. bakas-prod (Supabase)

- [ ] New project `bakas-prod`, region **Southeast Asia (Singapore)**: the privacy policy says so.
      Save the database password in your password manager.
- [ ] Put the tables in, from the project folder. `unlink` matters: it stops later commands from
      touching production by accident.
      ```bash
      npx supabase link --project-ref <prod-ref>
      npx supabase db push
      npx supabase functions deploy push --no-verify-jwt --project-ref <prod-ref>
      npx supabase unlink
      ```
- [ ] SQL editor, once: `select vault.create_secret('https://<prod-ref>.supabase.co', 'project_url');`
- [ ] Sign-in email: follow `supabase/templates/README.md`, with sender `auth@<your domain>`, and
      give the script the production ref: `supabase/templates/apply.sh <prod-ref>`.
- [ ] Authentication → Rate Limits: raise emails per hour (30 is too few for a beta).
- [ ] Push: Firebase → Project settings → Service accounts → *Generate new private key*, paste it into
      `bakas-prod` → Edge Functions → Secrets as `FIREBASE_SERVICE_ACCOUNT`, then delete the file.
- [ ] Communities: the first list is a draft. Check names and descriptions in the `communities`
      table.
- [ ] Look at `private.moderation_queue` every day while the beta runs.

## 4. Crash reports, usage numbers and `.env.beta`

- [ ] **Sentry**: new Flutter project, data region **EU** (the privacy policy says so). Copy the DSN.
- [ ] **PostHog**: EU cloud, new project. Copy the project API key (`phc_…`).
- [ ] Make `.env.beta` next to `.env`, with only these lines (it is ignored by git):
      ```
      SUPABASE_URL=https://<prod-ref>.supabase.co
      SUPABASE_PUBLISHABLE_KEY=sb_publishable_…
      SENTRY_DSN=…
      POSTHOG_API_KEY=phc_…
      ```

## 5. Android tools and upload key (once)

- [ ] Android Studio → Settings → Languages & Frameworks → Android SDK → SDK Tools → tick
      **Android SDK Command-line Tools (latest)** → Apply. Then run `flutter doctor --android-licenses`.
      Without them the store build stops with "failed to strip debug symbols".

Type the passwords yourself, and keep the `.jks` file and passwords in your password manager.

```bash
"/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool" -genkeypair -v -keystore ~/bakas-upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000
```

- [ ] Make `android/key.properties` (ignored by git):
      ```
      storeFile=/Users/<you>/bakas-upload.jks
      storePassword=…
      keyAlias=upload
      keyPassword=…
      ```
- [ ] In Play Console, accept **Play App Signing** when it offers.

## 6. Publish the privacy policy and terms

- [ ] Read `legal/privacy.md`, `legal/terms.md` and `legal/delete-account.md`. They describe what the
      app does, but aren't legal advice. Check the minimum age (13) too.
- [ ] Put the date in `privacy.md` and `terms.md`, and get that into `main`.
- [ ] GitHub → Settings → Pages → Source: **GitHub Actions**. Then Actions → Pages → Run workflow.
- [ ] Open https://moncito.github.io/bakas/privacy/, `/terms/` and `/delete-account/`.

## 7. Build and upload

Use a higher number each time.

```bash
tool/build_beta.sh android 2
```

- [ ] Play Console → Testing → Internal testing → upload the `.aab`, add testers' emails, send them
      the link.

```bash
tool/build_beta.sh ios 2
```

- [ ] First time only: open `ios/Runner.xcworkspace` in Xcode and choose your paid team for **Runner**
      and **BakasWidget** under Signing & Capabilities.
- [ ] Upload the `.ipa` with Apple's Transporter app, then App Store Connect → TestFlight → Internal
      testing.
- [ ] iPhone push stays off until Claude Code adds it (needs the paid account and an APNs key).

## 8. Try it on real phones first

On an iPhone and a cheap Android (₱8–10k), with the build from the store:

- [ ] Sign in with a new email: the code arrives, from Bakas.
- [ ] Check in with a photo, note, voice note and place. Open the day again.
- [ ] Airplane mode: check in, then reconnect. The grid catches up.
- [ ] Daily reminder arrives. Android may hold it back up to an hour to save battery.
- [ ] "On this day": turn it on in Settings (needs a check-in from a year or a month ago).
- [ ] Two phones: follow, share a photo, groove it. The notification arrives on Android.
- [ ] Stop sharing a photo (⋯ on the day). It leaves the other phone's feed after a refresh.
- [ ] Report and block. The report is in `private.moderation_queue`.
- [ ] Home-screen widget shows the grid, also the next day.
- [ ] The grid and time-dial feel smooth on the cheap Android.
- [ ] Export my data, then Delete account. Sign in again: everything is gone.

## 9. Store forms

**Play → Data safety.** Encrypted in transit: yes. People can ask for deletion: yes, with the
`/delete-account/` link.

| Data | Collected | Shared | Why |
|---|---|---|---|
| Name, email, user IDs | Yes | No | App functionality, account management |
| Photos | Yes, optional (only ones shared with friends) | No | App functionality |
| Other user-generated content (habits, check-ins) | Yes | No | App functionality |
| App interactions | Yes, optional | No | Analytics |
| Crash logs | Yes, optional | No | Analytics |
| Device or other IDs (notification ID) | Yes, optional | No | App functionality |
| Approximate location | Yes, optional, not kept (an 11 km area, for weather) | No | App functionality |

Voice notes, notes and moods: not collected, they stay on the phone.

**Apple → App Privacy.** The same, as in `ios/Runner/PrivacyInfo.xcprivacy`. Tracking: no.

## 10. Before more than 100 people

These aren't needed for internal testing, but are for Play *closed testing*, TestFlight
*external testers* and the public launch:

- [ ] **A way in for reviewers.** They can't get emailed codes, so one account opens with a fixed one.
      1. Put the function in production, from the project folder:
         ```bash
         npx supabase functions deploy review-sign-in --no-verify-jwt --project-ref <prod-ref>
         ```
      2. Make up six digits (not 123456, not the `bakas-dev` ones). Save them in your password
         manager and in `bakas-prod` → Edge Functions → Secrets as `REVIEW_CODE`.
      3. Sign in to the beta app once as `review@bakas.example` with that code. This also makes the
         sample friend, *Bakas Sample*.
      4. Apple → App Review Information, and Google → App content → Sign-in details: username
         `review@bakas.example`, password the six digits. In the notes: "Tap Continue with
         email, type this email, tap Send code, then enter the six digits. No email is sent. The code always works. The Friends
         tab has a sample post to try report and block on."

      Keep it on: Google expects it to keep working. Deleting `REVIEW_CODE` closes it at once.
      Five tries in 15 minutes lock it for a while.
- [ ] Screenshots, feature graphic and store descriptions (English and Filipino).
- [ ] Filipino text reviewed.
- [ ] Paid Open-Meteo plan before Bakas earns money.

## What to ask testers

After a week: What made you open Bakas? When did you forget it? Did you step back into a day? What
confused you? Would you miss it? Write the answers in `docs/VALIDATION.md`, in their own words.
