// ignore_for_file: deprecated_member_use

import 'package:intl/intl.dart';

import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';

/// The words the Upload queue page puts around its numbers.
abstract final class UploadQueueCopy {
  static const String title = 'Upload queue';
  static const String captionLeft = 'UPLOAD QUEUE';
  static const String captionRight = 'PHONE TO CLOUD';
  static const String waitingWord = 'waiting';
  static const String blockedWord = 'blocked';
  static const String leftWord = 'left';

  static const String chipUploading = 'Uploading';
  static const String chipAllUploaded = 'All uploaded';
  static const String chipNotSent = 'Not sent';
  static const String chipNoNetwork = 'No network';
  static const String chipWifiOnly = 'Wi-Fi only';
  static const String justNow = 'Just now';

  static const String uploadNow = 'Upload now';
  static const String retryUpload = 'Retry upload';
  static const String retry = 'Retry';
  static const String useData = 'Use data';
  static const String useMobileDataOnce = 'Use mobile data once';

  static const String failedTitle = 'Upload failed';
  static const String offlineTitle = 'You\u2019re offline';
  static const String offlineSub = 'Sends when back online';
  static const String offlineManualSub = 'Tap Upload now when back online';
  static const String waitingForWifiTitle = 'Waiting for Wi-Fi';
  static const String waitingForWifiSub = 'Wi-Fi only is on';
  static const String manualTitle = 'Upload after sync is off';
  static const String manualSub = 'Tap Upload now to send';
  static const String signedOutTitle = 'Signed out';
  static const String signedOutSub = 'Sign in to send your data.';
  static const String signIn = 'Sign in';

  static const String sendingLabel = 'Sending';
  static const String waitingLabel = 'Waiting';
  static const String cloudRejectedPlain = 'Cloud rejected';

  static const String savedUpload = 'Saved upload';

  static const String wifiOnlyTitle = 'Wi-Fi only';
  static const String wifiOnlySub = 'Saves mobile data';
  static const String afterSyncTitle = 'Upload after sync';
  static const String afterSyncSub = 'Sends when a sync ends';
  static const String choiceNotSaved = 'Choice not saved. Try again.';

  static const String noteBlocked = 'kept on phone';
  static const String noteEmpty = 'all caught up';
  static const String noteFailed = 'nothing is lost';
  static const String noteLoading = 'counting uploads';
  static const String noteOffline = 'will send later';
  static const String noteWaiting = 'safe on phone';
  static const String noteUploading = 'almost there';
  static const String noteWifiOnly = 'home soon';

  static DateTime _day(String key) => DateTime.parse('${key}T00:00:00Z');

  /// The size in decimal units: `5.3 MB`, `44.2 KB` below a megabyte and
  /// `512 B` below a kilobyte, so a small part never reads `0.0 MB`.
  static String size(int bytes) {
    if (bytes >= _kilobyteCeiling) return '${_megabytes(bytes)} MB';
    if (bytes >= 1000) return '${(bytes / 1000).toStringAsFixed(1)} KB';
    return '$bytes B';
  }

  /// From here a kilobyte value would round to `1000.0 KB`.
  static const int _kilobyteCeiling = 999950;

  static String _megabytes(int bytes) => (bytes / 1000000).toStringAsFixed(1);

  /// `3.4 of 5.3 MB`.
  static String sizeOf(int sent, int total) => total >= _kilobyteCeiling
      ? '${_megabytes(sent)} of ${size(total)}'
      : '${size(sent)} of ${size(total)}';

  /// `5.3 MB on phone`.
  static String onPhone(int bytes) => '${size(bytes)} on phone';

  /// `5.3 MB kept`.
  static String kept(int bytes) => '${size(bytes)} kept';

  /// `1 upload blocked`.
  static String blockedTitle(int count) =>
      '$count ${count == 1 ? 'upload' : 'uploads'} blocked';

  /// Why the newest blocked upload was not sent, in plain words. An account
  /// that differs is not the server's 409, and a 409 with its own code names
  /// that code.
  static String blockedCause(String? code) => switch (code) {
    destinationChangedCode =>
      'Prepared for another Cloud account, so it was not sent.',
    sessionConflictCode =>
      'The cloud already holds a different upload for this session.',
    final other? => 'The cloud refused it ($other).',
    null => 'The cloud refused it.',
  };

  /// What the blocked bytes do and what to do about them: they stay, and a
  /// fresh sync makes new data under a new session.
  static String blockedSub(String? code, int bytes) =>
      '${blockedCause(code)} ${size(bytes)} stays on this phone and is never '
      'sent again. Sync again to send fresh data.';

  /// `1 failed`.
  static String failedChip(int count) => '$count failed';

  /// `Cloud rejected \u00b7 1 of 3`.
  static String cloudRejected(int failed, int uploads) =>
      'Cloud rejected \u00b7 $failed of $uploads';

  /// `Saved Fri 27 Nov`: the day the upload was kept on the phone, which is
  /// not the day of the data in it.
  static String savedOn(String dayKey) =>
      'Saved ${DateFormat('EEE d MMM', 'en_US').format(_day(dayKey))}';

  /// `Oldest Fri 27`.
  static String oldest(String dayKey) =>
      'Oldest ${DateFormat('EEE d', 'en_US').format(_day(dayKey))}';

  /// `upload` for one, `uploads` for any other count: the hero's unit.
  static String uploadsUnit(int count) => count == 1 ? 'upload' : 'uploads';

  /// `Last sent 02:14`, the clock as the app reads it (IST).
  static String lastSent(DateTime at) =>
      'Last sent ${formatWallClock(istWallClock(at))}';

  /// `3 uploads sent`.
  static String uploaded(int count) => '$count ${uploadsUnit(count)} sent';
}
