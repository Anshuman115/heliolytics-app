#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

APK="build/app/outputs/flutter-apk/app-profile.apk"

if [[ ! -f "$APK" ]]; then
  echo "Missing $APK -- run ./tool/build_apk.sh first."
  exit 1
fi

if ! adb devices | grep -q 'device$'; then
  echo "No adb device connected."
  adb devices -l
  exit 1
fi

echo "Installing $APK..."
adb install -r "$APK"
echo "Done."
