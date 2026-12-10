# Auth email templates

Supabase sends the sign-in emails; the app signs in with the **6-digit code**
only (`EmailCode` screen). These files are the source of truth for what the
emails say. Supabase does not read them from the repo: after a change, paste
them into the dashboard (steps below), for `bakas-dev` first.

| File | Dashboard template | Subject |
|---|---|---|
| `sign_in_code.html` | Authentication → Emails → **Magic link or OTP** | `{{ .Token }} is your Bakas code` |
| `sign_in_code.html` (same file) | Authentication → Emails → **Confirm signup** | `{{ .Token }} is your Bakas code` |

Both templates get the same email: a first sign-in sends **Confirm signup**,
every later one sends **Magic link**. There is no link in the email on
purpose: a link opens the project's Site URL (a web page), not the app.

## One-time setup per Supabase project

Custom SMTP is needed before Supabase lets you edit templates, and before it
sends to anyone outside the Supabase organization.

1. **Resend** (resend.com): add and verify the sending domain (DNS records at
   the domain provider), then create an API key with *Sending access* for
   that domain. The key only ever goes into the Supabase form below.
   **No domain yet (bakas-dev today):** skip the domain and send from
   Resend's shared `onboarding@resend.dev`. Resend then only delivers to the
   email the Resend account was made with — fine while Sainty is the only
   tester; switch the sender to the real domain before anyone else signs in.
2. **Supabase → Authentication → Emails → SMTP Settings**, enable custom SMTP:
   - Sender email: `auth@<your domain>` — Sender name: `Bakas`
   - Host `smtp.resend.com`, port `465`, username `resend`,
     password: the Resend API key
3. **Authentication → Sign In / Providers → Email**:
   - Email OTP length: **6** (the app has six boxes)
   - Email OTP expiration: **600** seconds (the app and the email say
     10 minutes)
4. Apply the templates, subjects and OTP settings with the script (pasting
   in the dashboard is easy to lose):
   `supabase/templates/apply.sh [project-ref]` — it asks for a personal
   access token (Account → Access Tokens), pushes everything, and prints the
   settings back so you can check them. Revoke the token afterwards.
5. **Authentication → Rate Limits**: custom SMTP starts at 30 emails an hour;
   raise it before a beta.

Check: sign in from the app with a new address and an existing one; both
emails should show the code and come from *Bakas*.
