#!/usr/bin/env bash
# Applies the Bakas sign-in email to a Supabase project's Auth settings
# (Magic link + Confirm signup templates and subjects, 6-digit codes that
# expire in 10 minutes), then reads the settings back to check.
#
# Usage, from the repo root:
#   SUPABASE_ACCESS_TOKEN=sbp_... supabase/templates/apply.sh [project-ref]
#
# The token is a personal access token (dashboard → Account → Access Tokens).
# Keep it out of files and git; revoke it when you're done.
# project-ref defaults to bakas-dev. Never point this at production without
# Sainty's say-so.
set -euo pipefail

ref="${1:-zijujfwaftvanfnisabj}"
dir="$(cd "$(dirname "$0")" && pwd)"
api="https://api.supabase.com/v1/projects/$ref/config/auth"

if [[ -z "${SUPABASE_ACCESS_TOKEN:-}" ]]; then
  read -rs -p "Supabase access token: " SUPABASE_ACCESS_TOKEN
  echo
fi

subject='{{ .Token }} is your Bakas code'
body="$(jq -n \
  --rawfile html "$dir/sign_in_code.html" \
  --arg subject "$subject" \
  '{
    mailer_subjects_magic_link: $subject,
    mailer_templates_magic_link_content: $html,
    mailer_subjects_confirmation: $subject,
    mailer_templates_confirmation_content: $html,
    mailer_otp_length: 6,
    mailer_otp_exp: 600
  }')"

curl -fsS -X PATCH "$api" \
  -H "Authorization: Bearer $SUPABASE_ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d "$body" > /dev/null

curl -fsS "$api" -H "Authorization: Bearer $SUPABASE_ACCESS_TOKEN" | jq '{
  magic_link_subject: .mailer_subjects_magic_link,
  magic_link_has_code: (.mailer_templates_magic_link_content | contains("{{ .Token }}")),
  confirm_signup_subject: .mailer_subjects_confirmation,
  confirm_signup_has_code: (.mailer_templates_confirmation_content | contains("{{ .Token }}")),
  otp_length: .mailer_otp_length,
  otp_expiry_seconds: .mailer_otp_exp,
  custom_smtp_sender: .smtp_sender_name
}'
