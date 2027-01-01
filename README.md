<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/images/wordmark-white.svg">
    <img src=".github/images/wordmark-black.svg" alt="Heliolytics" width="340">
  </picture>
</p>

<h3 align="center">The Android app for your Amazfit Helio Strap and your own server</h3>

<p align="center">
  <a href="https://github.com/Anshuman115/heliolytics-app/releases/latest/download/heliolytics-arm64.apk"><b>Download the APK</b></a> ·
  <a href="https://heliolytics.anshuman115.in">Website</a> ·
  <a href="https://heliolytics.anshuman115.in/self-hosting/">Setup guide</a>
</p>

![Today, a night's sleep, a year of recovery and a live run, with sample data](.github/images/app.webp)

## What it does

Heliolytics reads your Helio Strap over Bluetooth and sends the data to a [server you run](https://github.com/Anshuman115/heliolytics). The server works out the numbers, and the app shows them.

- **Today:** recovery, sleep, steps, body signals, stress and your workouts on one screen.
- **Night:** sleep stages, naps and your sleep score. You can correct a night the strap got wrong.
- **Trends:** 15 measurements by day, most of them also by week, month or six months. Recovery, sleep, stress, heart rate variability and resting heart rate also show a full year.
- **Workouts:** pick one of 45 sports and record the time with live heart rate from the strap. Runs, walks, hikes, rides and other outdoor sports can also record a GPS route.
- **Strap:** battery, alarms, phone alerts and find my strap.
- **Offline:** days you have opened stay on the phone, and new data waits until your server is back.

## New features

![Setting a heart rate limit before a run, a finished run, personal bests and Habit Age, with sample data](.github/images/features.webp)

- **Heart rate limit:** choose a limit before you start. The strap buzzes when your heart rate stays above it for 10 seconds.
- **Route map:** open a finished outdoor workout to see its route, and tap a kilometre to find it on the map. You can share the route as a GPX file, which other map and running apps can open.
- **Personal bests:** your longest run, your fastest 1, 5 and 10 km, and your most steps in a day.
- **Workout detection:** the strap can notice a workout you did not start. You choose how sensitive it is.
- **Health alerts:** the phone shows a notification when the strap reports a high or low heart rate, high stress, low blood oxygen or an irregular rhythm. These are not a diagnosis.
- **Habit Age:** an age estimate from six habits, updated weekly. It needs your birth date, your sex and at least 30 days of data. It is not a medical age.
- **Phone vibration:** the phone vibrates when you start, pause or end a workout, when you change heart rate zone, and when a sync you started fails.

## Install

1. [Set up your server](https://heliolytics.anshuman115.in/self-hosting/). The app does not work without one.
2. Download [heliolytics-arm64.apk](https://github.com/Anshuman115/heliolytics-app/releases/latest/download/heliolytics-arm64.apk) on your Android phone and open it. If an older phone says the app can't be installed, use [heliolytics-arm32.apk](https://github.com/Anshuman115/heliolytics-app/releases/latest/download/heliolytics-arm32.apk) instead.
3. Enter your server address and password.
4. Add your strap's 32-character key, then pair the strap. Close the Zepp app first, because the strap talks to one app at a time.

The first sync can take up to 30 minutes. Later ones only fetch what is new.

The app looks for a new release on GitHub once a day, and **You > About > Updates** downloads and installs it. You can also install the new APK over the old one yourself. Uninstalling first deletes anything that has not been uploaded.

## On a bigger screen

The [browser dashboard](https://dashboard-heliolytics.anshuman115.in) shows the same data. Sign in with the same address and password, or look at the [demo](https://dashboard-heliolytics.anshuman115.in/demo/).

<a href="https://dashboard-heliolytics.anshuman115.in/demo/"><img src=".github/images/dashboard.webp" alt="The Heliolytics browser dashboard with sample data"></a>

## Privacy

Your health data goes to your own server. The server sign-in and strap key are kept in the phone's secure storage, and the app only accepts https addresses. The route map draws tiles from [OpenFreeMap](https://openfreemap.org), which sees the map area you view but not your route. The update check asks GitHub for the newest release and sends nothing about you. The app also counts how it is used, without your health data; see [App usage](#app-usage).

## Development

The app is written in Flutter. `.fvmrc` has the version, and [FVM](https://fvm.app) (a Flutter version manager) installs it. Android builds need JDK 21 installed; `android/gradle/gradle-daemon-jvm.properties` makes Gradle use it.

```sh
fvm flutter pub get
fvm flutter run
```

To use a server on your computer, run `adb reverse tcp:8080 tcp:8080` and enter `http://127.0.0.1:8080` in a debug build. `tool/integration.sh` tests the app against a local server.

<details>
<summary>Making a release</summary>

1. Raise `version` in `pubspec.yaml` and merge to `main`.
2. Tag `main` with the same version, for example `v1.0.3`, and push the tag.

GitHub Actions then builds and publishes `heliolytics-arm64.apk` and `heliolytics-arm32.apk`. The repository variable `RYBBIT_SITE_ID` turns on [app usage](#app-usage); without it the app sends none. It needs two repository secrets, `ANDROID_KEYSTORE_BASE64` and `ANDROID_KEYSTORE_PASSWORD`, for a PKCS12 keystore with the key alias `heliolytics`. Back up the keystore: without it, no phone can update.

</details>

## The other repositories

- [heliolytics](https://github.com/Anshuman115/heliolytics): the server
- [heliolytics-web](https://github.com/Anshuman115/heliolytics-web): the website and the dashboard

## App usage

The released app tells me how it is used, so I can see what is worth improving and where it breaks. This is on by default. Turn it off in **You > About > Share app usage**.

- **Sent:** the screens you open, whether a sync worked, the type of an error and where in the code it happened, the app version, the Android version, and a random number made at install, so one phone counts once. Turning it off deletes that number.
- **Never sent:** health values, dates or workouts you look at, strap details, your server address, your location, or anything you type.

It goes to a [Rybbit](https://github.com/rybbit-io/rybbit) server I run, not to another company. Rybbit works out a rough area, such as the city, from the internet address and does not store the address. An app you build from this source sends nothing.

## License

[Apache 2.0](LICENSE). Heliolytics is an independent project and is not affiliated with Amazfit or Zepp.
