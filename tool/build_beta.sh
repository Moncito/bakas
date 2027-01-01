#!/usr/bin/env bash
# Builds Bakas for beta testers, after checking nothing from development is
# left in it. See docs/BETA.md.
#
# Usage, from the repo root:
#   tool/build_beta.sh android|ios <build number>
#
# The build number must be higher than the last one uploaded to that store.
set -euo pipefail
cd "$(dirname "$0")/.."

env_file=.env.beta
dev_ref=zijujfwaftvanfnisabj

fail() { echo "✗ $1" >&2; exit 1; }
value() { sed -n "s/^$1=//p" "$env_file" | tail -1; }

platform="${1:-}"
number="${2:-}"
[[ "$platform" == android || "$platform" == ios ]] ||
  fail "Say which phone: tool/build_beta.sh android|ios <build number>"
[[ "$number" =~ ^[1-9][0-9]*$ ]] || fail "Give a build number, e.g. 2."
[[ -f "$env_file" ]] || fail "$env_file is missing (docs/BETA.md, step 4)."

# Only settings the app reads may be there: anything else, like a secret key,
# has no business in a build.
allowed='SUPABASE_URL|SUPABASE_PUBLISHABLE_KEY|SENTRY_DSN|POSTHOG_API_KEY|POSTHOG_HOST'
extra="$(grep -vE "^[[:space:]]*(#|$)|^($allowed)=" "$env_file" | cut -d= -f1 || true)"
[[ -z "$extra" ]] || fail "$env_file has settings that don't belong in a build: $extra"

url="$(value SUPABASE_URL)"
[[ "$url" == https://* ]] || fail "SUPABASE_URL is missing from $env_file."
[[ "$url" != *"$dev_ref"* ]] || fail "SUPABASE_URL is bakas-dev. Use bakas-prod."
[[ "$(value SUPABASE_PUBLISHABLE_KEY)" == sb_publishable_* ]] ||
  fail "SUPABASE_PUBLISHABLE_KEY must be the publishable key (sb_publishable_...)."
[[ -n "$(value SENTRY_DSN)" ]] || echo "! No SENTRY_DSN: you won't see crashes."
[[ -n "$(value POSTHOG_API_KEY)" ]] || echo "! No POSTHOG_API_KEY: no usage numbers."

args=(--release --build-number "$number" --dart-define-from-file="$env_file")
if [[ "$platform" == android ]]; then
  [[ -f android/key.properties ]] ||
    fail "android/key.properties is missing (docs/BETA.md, step 5)."
  [[ -f android/app/google-services.json ]] ||
    echo "! No google-services.json: this build has no push notifications."
  flutter build appbundle "${args[@]}"
  echo "✓ Upload build/app/outputs/bundle/release/app-release.aab to Play Console."
else
  flutter build ipa "${args[@]}"
  echo "✓ Upload the .ipa in build/ios/ipa with Apple's Transporter app."
fi
