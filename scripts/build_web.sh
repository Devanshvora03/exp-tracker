#!/usr/bin/env bash
# Build the website so household members can use Hearth without installing the APK.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ -f "$ROOT/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "$ROOT/.env"
  set +a
fi

if [[ -z "${SUPABASE_URL:-}" || -z "${SUPABASE_ANON_KEY:-}" || -z "${HOUSEHOLD_PIN:-}" || -z "${HOUSEHOLD_PASSWORD:-}" ]]; then
  echo "Copy .env.example to .env and fill in SUPABASE_URL, SUPABASE_ANON_KEY, HOUSEHOLD_PIN, and HOUSEHOLD_PASSWORD."
  exit 1
fi

flutter build web --release \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  --dart-define=HOUSEHOLD_PIN="$HOUSEHOLD_PIN" \
  --dart-define=HOUSEHOLD_PASSWORD="$HOUSEHOLD_PASSWORD"

echo
echo "Website: $ROOT/build/web"
