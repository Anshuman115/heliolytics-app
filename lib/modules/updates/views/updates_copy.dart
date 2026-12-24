import 'package:intl/intl.dart';

import 'package:heliolytics/core/utils/relative_time.dart';
import 'package:heliolytics/data/services/app/app_update_service.dart';
import 'package:heliolytics/data/services/app/release_service.dart';

/// The words the Updates screen puts around its numbers.
abstract final class UpdatesCopy {
  static const String title = 'Updates';
  static const String separator = ' \u00b7 ';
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
  static const String rateLimited = 'GitHub is busy. Try again in an hour.';
  static const String unreadable = 'The release could not be read.';
  static const String nothingChecked = 'The check did not finish';
  static const String notCheckedYet = 'Not checked yet';

  static String checkFailedLine(ReleaseCheckFailure? failure) =>
      failure == ReleaseCheckFailure.rateLimited ? rateLimited : unreadable;

  static String checkedAgo(DateTime? at, DateTime now) =>
      at == null ? notCheckedYet : 'Checked ${timeAgo(at, now)}';

  static String lastChecked(DateTime? at, DateTime now) =>
      at == null ? notCheckedYet : 'Last checked ${timeAgo(at, now)}';

  static final DateFormat _date = DateFormat('d MMM yyyy');

  static String? releaseDate(DateTime? at) =>
      at == null ? null : _date.format(at.toLocal());

  static String releaseLine(String version, String? date) =>
      date == null ? '$vPrefix$version' : '$vPrefix$version$separator$date';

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

  /// `11 / 18 MB`.
  static String progressCounter(int downloadedBytes, int? sizeBytes) =>
      sizeBytes == null
      ? sizeShort(downloadedBytes)
      : '${_mb(downloadedBytes)} / ${sizeShort(sizeBytes)}';

  static int _mb(int bytes) => (bytes / 1000000).round();

  static String percent(double progress) => '${(progress * 100).round()}%';

  static String sizeShort(int bytes) => '${_mb(bytes)} MB';

  static String installButton(int? sizeBytes) => sizeBytes == null
      ? 'Install'
      : 'Install$separator${sizeShort(sizeBytes)}';

  static String readyToInstall(int? sizeBytes) => sizeBytes == null
      ? 'ready to install'
      : '${sizeShort(sizeBytes)}${separator}ready to install';

  static String onMobileData(int sizeBytes) =>
      '${sizeShort(sizeBytes)} on mobile data';

  // Hero subs.
  static const String closesWhenDone = 'The app closes when done';
  static const String nothingInstalled = 'Nothing was installed';
  static const String askingForVersions = 'Asking for new versions';
  static const String workoutRecording = 'A workout is recording';
  static const String noApk = 'No download for this phone';

  static const String verifiedLine = 'Download checked';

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
  static const String allowInstallsSub =
      'Android needs this so Heliolytics can install its own update.';

  // Buttons.
  static const String checkNow = 'Check now';
  static const String later = 'Later';
  static const String cancel = 'Cancel';
  static const String installingButton = 'Installing\u2026';
  static const String startAgain = 'Start again';
  static const String tryAgain = 'Try again';
  static const String retry = 'Retry';
  static const String installingWord = 'Installing';
  static const String openReleasePage = 'Open release page';
  static const String waitsForWorkout = 'Waits for your workout';
  static const String openSettings = 'Open settings';

  // Hand notes.
  static const String noteCurrent = "you're current";
  static const String noteCheckedAfter = 'checked after it lands';
  static const String noteOneMoment = 'one moment';
  static const String noteAfterRun = 'after your run';

  static String failureTitle(UpdateFailure failure) => switch (failure) {
    UpdateFailure.download || UpdateFailure.checksum => 'Download stopped',
    UpdateFailure.noSpace => 'Not enough space',
    UpdateFailure.declined => 'Install cancelled',
    UpdateFailure.signature => "Can't update this copy",
    UpdateFailure.install => 'Install failed',
  };

  static String failureLine(UpdateFailure failure) => switch (failure) {
    UpdateFailure.download => 'Check your connection and try again.',
    UpdateFailure.checksum => "Checksum didn't match",
    UpdateFailure.noSpace => 'Free some space and try again.',
    UpdateFailure.declined => 'You can install it any time.',
    UpdateFailure.signature =>
      'It was signed by someone else. Uninstalling it deletes its data.',
    UpdateFailure.install => 'Android did not install it.',
  };
}
