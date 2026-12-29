#!/usr/bin/env bash
# Build a release APK for the household phones.
# Requires SUPABASE_URL and SUPABASE_ANON_KEY in the environment.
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
  echo "Set SUPABASE_URL, SUPABASE_ANON_KEY, HOUSEHOLD_PIN, and HOUSEHOLD_PASSWORD before building."
  exit 1
fi

export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home}"
export PATH="$JAVA_HOME/bin:$PATH"
export ANDROID_HOME="${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"

flutter build apk --release \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  --dart-define=HOUSEHOLD_PIN="$HOUSEHOLD_PIN" \
  --dart-define=HOUSEHOLD_PASSWORD="$HOUSEHOLD_PASSWORD"

echo
echo "APK: $ROOT/build/app/outputs/flutter-apk/app-release.apk"
