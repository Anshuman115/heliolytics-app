#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ ! -f config.json ]]; then
  echo "Missing config.json. Copy config.example.json to config.json and set API_URL and API_KEY."
  exit 1
fi

# Flutter 3.32.x may exit non-zero from pub get if no device is connected.
# Dependencies still resolve fine — ignore the exit code.
fvm flutter pub get || true
fvm flutter build apk --debug \
  --no-tree-shake-icons \
  --dart-define-from-file=config.json


echo ""
echo "APK: build/app/outputs/flutter-apk/app-release.apk"
echo "Install: adb install -r build/app/outputs/flutter-apk/app-release.apk"
