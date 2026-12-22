#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

DEVICE_ID="${1:-}"

if [[ ! -f config.json ]]; then
  echo "Missing config.json. Copy config.example.json to config.json and set API_URL and API_KEY."
  exit 1
fi

args=(
  fvm flutter run
  --no-pub
  --dart-define-from-file=config.json
)

if [[ -n "$DEVICE_ID" ]]; then
  args+=(--device-id "$DEVICE_ID")
fi

exec "${args[@]}"
