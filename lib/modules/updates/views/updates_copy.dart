import 'package:heliolytics/core/utils/relative_time.dart';
import 'package:heliolytics/modules/updates/controllers/updates_controller.dart';

/// The words the Updates screen puts around its numbers.
abstract final class UpdatesCopy {
  static const String title = 'Updates';
  static const String separator = ' \u00b7 ';
  static const String dash = '\u2014';
  static const String vPrefix = 'v';

  // Chips.
  static const String upToDateChip = 'Up to date';
  static const String newChip = 'New';
  static const String downloadingChip = 'downloading';
  static const String failedChip = 'Failed';
  static const String checkingChip = 'Checking\u2026';
  static const String uncheckedChip = 'Unchecked';
  static const String cantReach = "Can't reach updates";
  static const String checkFailedTitle = "Couldn't check";
  static const String checkFailedLine = 'The server returned an error';
  static const String nothingChecked = 'The check did not finish';
  static const String notServed = 'Updates cannot be checked here';

  static String checkedAgo(DateTime? at, DateTime now) =>
      'Checked ${timeAgo(at ?? now, now)}';

  static String lastChecked(DateTime? at, DateTime now) =>
      'Last checked ${timeAgo(at ?? now, now)}';

  /// `You have v1.0.2 · 18 MB`.
  static String youHave(String installed, int? sizeBytes) {
    final have = 'You have $vPrefix$installed';
    return sizeBytes == null ? have : '$have$separator${sizeShort(sizeBytes)}';
  }

  /// `11 of 18 MB · v1.1.0`.
  static String progressLine(
    int downloadedBytes,
    int? sizeBytes,
    String version,
  ) {
    final of = sizeBytes == null
        ? sizeShort(downloadedBytes)
        : '${_mb(downloadedBytes)} of ${sizeShort(sizeBytes)}';
    return '$of$separator$vPrefix$version';
  }

  /// `11 / 18 MB`; the same count with no size shows the received bytes.
  static String progressCounter(int downloadedBytes, int? sizeBytes) =>
      sizeBytes == null
      ? sizeShort(downloadedBytes)
      : '${_mb(downloadedBytes)} / ${sizeShort(sizeBytes)}';

  static int _mb(int bytes) => (bytes / 1000000).round();

  /// `62%`, the hero's number while the APK downloads.
  static String percent(double progress) => '${(progress * 100).round()}%';

  /// `18 MB`, rounded to the nearest megabyte.
  static String sizeShort(int bytes) => '${_mb(bytes)} MB';

  /// `Install · 18 MB`, or `Install` without a size.
  static String installButton(int? sizeBytes) => sizeBytes == null
      ? 'Install'
      : 'Install$separator${sizeShort(sizeBytes)}';

  /// `18 MB · ready to install`.
  static String readyToInstall(int? sizeBytes) => sizeBytes == null
      ? 'ready to install'
      : '${sizeShort(sizeBytes)}${separator}ready to install';

  // Hero subs.
  static const String closesWhenDone = 'The app closes when done';
  static const String nothingInstalled = 'Nothing was installed';
  static const String askingForVersions = 'Asking for new versions';
  static const String workoutRecording = 'A workout is recording';

  /// `Verified · signed by Heliolytics`.
  static const String verifiedLine =
      'Verified${separator}signed by Heliolytics';

  // Card captions.
  static const String whatsNew = "WHAT'S NEW";
  static const String downloadingCaption = 'DOWNLOADING';
  static const String installingCaption = 'INSTALLING';
  static const String stoppedAtCaption = 'STOPPED AT';
  static const String checkingCaption = 'CHECKING';

  // Rows.
  static const String allReleasesTitle = 'All releases';
  static const String allReleasesSub = 'Release page';
  static const String allowInstallsTitle = 'Allow installs';
  static const String allowInstallsSub = 'Android asks once';

  // Buttons.
  static const String checkNow = 'Check now';
  static const String later = 'Later';
  static const String cancel = 'Cancel';
  static const String installingButton = 'Installing\u2026';
  static const String tryAgain = 'Try again';
  static const String retry = 'Retry';
  static const String installingWord = 'Installing';
  static const String openReleasePage = 'Open release page';
  static const String waitsForWorkout = 'Waits for your workout';
  static const String openSettings = 'Open settings';

  // Hand notes, one per state OpenPencil draws.
  static const String noteCurrent = "you're current";
  static const String noteCheckedAfter = 'checked after it lands';
  static const String noteOneMoment = 'one moment';
  static const String noteAfterRun = 'after your run';

  // Failure banner.
  static const String downloadStopped = 'Download stopped';
  static const String installFailed = 'Install failed';
  static const String notAvailable = 'Not available on this phone yet';

  /// The banner's title for [failure].
  static String failureTitle(UpdateFailure failure) => switch (failure) {
    UpdateFailure.install => installFailed,
    UpdateFailure.unavailable => notAvailable,
    _ => downloadStopped,
  };

  /// The banner's one-line reason for [failure].
  static String failureLine(UpdateFailure failure) => switch (failure) {
    UpdateFailure.checksum => "Checksum didn't match",
    UpdateFailure.signature => "Signature didn't match",
    UpdateFailure.unavailable => notAvailable,
    UpdateFailure.download => downloadStopped,
    UpdateFailure.install => installFailed,
  };
}
