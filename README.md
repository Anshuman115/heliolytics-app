# Heliolytics App

Flutter phone client for a personal wearable-health system. It pairs with a strap,
uploads raw bytes to your Go server and displays the parsed results.

## How the product fits together

| Repo | Responsibility |
|---|---|
| heliolytics-app | Bluetooth, onboarding, sync, mobile screens |
| heliolytics | Historical health parsing, storage, summaries and API |
| heliolytics-web | Server-side metric reads and browser dashboard |

The app fetches twelve band data types. Go owns their historical health parsing.
Flutter decodes transport framing and expands API responses for display; it does
not calculate the backend recovery score, readiness components or training load.

## What you can use

- Home: sleep, recovery and training-load rings, daily insight, activities and up to eight health tiles.
- Health: baseline, live HR access, stress and metric detail views.
- Activity: recorded workouts, heuristic auto-detected activities and detail charts with HR zones.
- More: device status, cloud settings, alerts, diagnostics, logs and About.
- Setup: profile, Bluetooth permissions, scan, auth key, connection and backfill choice.

Sleep detail opens from Home or the metric route. `SleepHubScreen` exists in source
but is not a tab in the current shell. AI, journaling and configurable personal
goals are not implemented.

## Your server

The app works with one Heliolytics server, which you run yourself. Setup asks for its
URL and your password; You › Server changes them later.

- Sign-in returns a token for this phone, kept in platform secure storage. Every
  request sends it as `Authorization: Bearer`.
- When the server signs the phone out, the app asks for the password again. Saved
  data stays readable and uploads wait on the phone.
- Saved data belongs to the server, not to its URL, so a new address keeps it.
- Only HTTPS works. Debug builds also accept `http://` on a loopback host.

## Local storage

The server token, the strap auth key and the strap address use platform secure
storage. The profile and the app's settings use shared preferences. Closed-day server responses are
cached in Hive. Session metadata and diagnostic logs also remain on-device;
user-triggered raw dumps are separate files.

## Install

Download `heliolytics.apk` from the [latest release](https://github.com/Anshuman115/heliolytics-app/releases/latest)
on your Android phone and open it.

## Build

Use the Flutter version in `.github/workflows/ci.yml` and a connected device:

```sh
flutter pub get
flutter run
```

For a local server, run `adb reverse tcp:8080 tcp:8080` and enter `http://127.0.0.1:8080`
as the server URL. `tool/integration.sh` runs the app's services against a local backend.

## Release

1. Raise `version` in `pubspec.yaml` and merge to `main`.
2. Tag `main` with the same version, for example `v1.0.3`, and push the tag.

The release workflow builds and publishes the APK. It needs two repository secrets:
`ANDROID_KEYSTORE_BASE64` and `ANDROID_KEYSTORE_PASSWORD`, for a PKCS12 keystore with
the key alias `heliolytics`. Back the keystore up: without it, no phone can update.

[Apache License 2.0](LICENSE).
