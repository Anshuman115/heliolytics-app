#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

fvm flutter build apk --profile

APK="build/app/outputs/flutter-apk/app-profile.apk"
echo "APK: $APK"
echo "Install: adb install -r $APK"
