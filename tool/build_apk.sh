#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ ! -f config.json ]]; then
  echo "Missing config.json. Copy config.example.json to config.json and set API_URL and API_KEY."
  exit 1
fi

fvm flutter build apk --profile --dart-define-from-file=config.json

APK="build/app/outputs/flutter-apk/app-profile.apk"
echo "APK: $APK"
echo "Install: adb install -r $APK"
