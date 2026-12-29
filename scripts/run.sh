#!/usr/bin/env bash
# Run Hearth with the Supabase keys from .env.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ -f "$ROOT/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "$ROOT/.env"
  set +a
fi

if [[ -z "${HOUSEHOLD_PIN:-}" || -z "${HOUSEHOLD_PASSWORD:-}" ]]; then
  echo "Copy .env.example to .env and fill in HOUSEHOLD_PIN and HOUSEHOLD_PASSWORD."
  exit 1
fi

if [[ -z "${SUPABASE_URL:-}" || -z "${SUPABASE_ANON_KEY:-}" ]]; then
  echo "Copy .env.example to .env and fill in SUPABASE_URL and SUPABASE_ANON_KEY."
  echo "Without those values the app starts in local demo mode."
  flutter run \
    --dart-define=HOUSEHOLD_PIN="$HOUSEHOLD_PIN" \
    --dart-define=HOUSEHOLD_PASSWORD="$HOUSEHOLD_PASSWORD" \
    "$@"
  exit 0
fi

flutter run \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  --dart-define=HOUSEHOLD_PIN="$HOUSEHOLD_PIN" \
  --dart-define=HOUSEHOLD_PASSWORD="$HOUSEHOLD_PASSWORD" \
  "$@"
