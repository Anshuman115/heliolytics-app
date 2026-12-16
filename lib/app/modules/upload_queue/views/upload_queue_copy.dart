// ignore_for_file: deprecated_member_use

import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/utils/display_format.dart';
import 'package:heliolytics/app/modules/upload_queue/controllers/upload_queue_controller.dart';

/// The words the Upload queue page puts around its numbers.
abstract final class UploadQueueCopy {
  static const String title = 'Upload queue';
  static const String captionLeft = 'UPLOAD QUEUE';
  static const String captionRight = 'PHONE TO CLOUD';
  static const String nightsWord = 'nights';
  static const String waitingWord = 'waiting';
  static const String leftWord = 'left';

  static const String chipUploading = 'Uploading';
  static const String chipAllUploaded = 'All uploaded';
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
  static const String waitingForWifiTitle = 'Waiting for Wi-Fi';
  static const String waitingForWifiSub = 'Mobile data is off';

  static const String sentLabel = 'Sent';
  static const String waitingLabel = 'Waiting';
  static const String cloudRejectedPlain = 'Cloud rejected';

  static const String lastSevenNights = 'LAST 7 NIGHTS';
  static const String allSent = 'All sent';

  static const String wifiOnlyTitle = 'Wi-Fi only';
  static const String wifiOnlySub = 'Saves mobile data';
  static const String afterSyncTitle = 'Upload after sync';
  static const String afterSyncSub = 'Sends each night';

  static const String noteEmpty = 'all caught up';
  static const String noteFailed = 'nothing is lost';
  static const String noteLoading = 'counting nights';
  static const String noteOffline = 'will send later';
  static const String noteWaiting = 'safe on phone';
  static const String noteUploading = 'almost there';
  static const String noteWifiOnly = 'home soon';

  static const Map<String, String> _kindLabels = {
    'sleep': 'Sleep',
    'hr': 'HR',
    'steps': 'steps',
  };

  static DateTime _day(String key) => DateTime.parse('${key}T00:00:00Z');

  /// `5.3 MB`, in decimal megabytes.
  static String size(int bytes) => '${_megabytes(bytes)} MB';

  static String _megabytes(int bytes) => (bytes / 1000000).toStringAsFixed(1);

  /// `3.4 of 5.3 MB`.
  static String sizeOf(int sent, int total) =>
      '${_megabytes(sent)} of ${size(total)}';

  /// `5.3 MB on phone`.
  static String onPhone(int bytes) => '${size(bytes)} on phone';

  /// `5.3 MB kept`.
  static String kept(int bytes) => '${size(bytes)} kept';

  /// `1 failed`.
  static String failedChip(int count) => '$count failed';

  /// `Cloud rejected \u00b7 1 of 3`.
  static String cloudRejected(int failed, int nights) =>
      'Cloud rejected \u00b7 $failed of $nights';

  /// `Fri 27 Nov`.
  static String night(String dayKey) =>
      DateFormat('EEE d MMM', 'en_US').format(_day(dayKey));

  /// `Oldest Fri 27`.
  static String oldest(String dayKey) =>
      'Oldest ${DateFormat('EEE d', 'en_US').format(_day(dayKey))}';

  /// `T`, the narrow weekday under a night dot.
  static String initial(String dayKey) =>
      DateFormat('EEEEE', 'en_US').format(_day(dayKey));

  /// `Sleep \u00b7 HR \u00b7 steps`.
  static String kinds(List<String> codes) =>
      codes.map((code) => _kindLabels[code] ?? code).join(' \u00b7 ');

  /// `Sending \u00b7 1.4 of 2.1 MB`.
  static String sending(UploadNightRow row) =>
      'Sending \u00b7 ${sizeOf(row.sentBytes, row.night.bytes)}';

  /// `64%`.
  static String percent(int value) => '$value%';

  /// `Last sent 02:14`, the clock as the app reads it (IST).
  static String lastSent(DateTime at) =>
      'Last sent ${formatWallClock(istWallClock(at))}';

  /// `3 nights uploaded`.
  static String uploaded(int nights) =>
      '$nights ${nights == 1 ? 'night' : 'nights'} uploaded';
}
