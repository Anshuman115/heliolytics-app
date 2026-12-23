// ignore_for_file: deprecated_member_use

import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/off_body/strap_off_body_service.dart';
import 'package:heliolytics/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/modules/strap_wear/controllers/strap_wear_controller.dart';

/// The words the Wear page puts around its numbers.
abstract final class StrapWearCopy {
  static const String retrying = 'Retrying…';
  static const String connecting = 'Connecting…';
  static const String stop = 'Stop';

  static String reminderFailed(Object error) => switch (error) {
    BandUnavailable(:final message) => "Couldn't change. $message",
    StrapSwitchUnsupported() => "Couldn't change. $error",
    _ => "Couldn't change. The strap did not accept it.",
  };

  static String findFailed(FindDeviceFailure failure) => switch (failure) {
    FindDeviceFailure.notSupported => "This strap can't buzz.",
    FindDeviceFailure.startFailed => "Couldn't buzz the strap.",
    FindDeviceFailure.stopFailed => "Couldn't stop the buzz.",
  };
  static const String title = 'Wear';
  static const String wearCaps = 'WEAR';
  static const String dash = '\u2014';
  static const String separator = ' \u00b7 ';

  static const String today = 'TODAY';
  static const String last7Days = 'LAST 7 DAYS';
  static const String loading = 'Loading';
  static const String unavailable = 'Unavailable';
  static const String retry = 'Retry';
  static const String find = 'Find';
  static const String scan = 'Scan';
  static const String allow = 'Allow';
  static const String why = 'Why';
  static const String hide = 'Hide';

  static const String hourWorn = 'Worn';
  static const String hourOff = 'Off';

  static const String offBodyReminder = 'Off-body reminder';
  static const String strapBuzzesWhenRemoved = 'Strap buzzes when removed';

  static const String offlineTitle = "You're offline";
  static const String showingSavedCopy = 'Showing saved copy';
  static const String historyFailedTitle = "Couldn't load wear";
  static const String cloudDidNotAnswer = "Cloud didn't answer";
  static const String strapNotConnected = 'Strap not connected';
  static const String wearUnknownNow = 'Wear unknown now';
  static const String noPermissionTitle = 'Phone alerts are off';
  static const String allowNotifications = 'Allow notifications';
  static const String offTitle = 'Strap is off';
  static const String noWearData = 'No wear data';
  static const String partDayTitle = 'Gaps today';

  static const String onCharger = 'On charger';
  static const String wearDataPaused = 'Wear data paused';
  static const String noHistory = 'No history';
  static const String fromStrap = 'From strap';
  static const String savedCopy = 'Saved copy';
  static const String notLive = 'Not live';
  static const String strapStillBuzzes = 'Strap still buzzes';

  /// The hand-written footer line for each note.
  static String footer(WearFooterNote note) => switch (note) {
    WearFooterNote.readingWrist => 'reading wrist',
    WearFooterNote.tryAgain => 'try again',
    WearFooterNote.offline => 'offline',
    WearFooterNote.putItOn => 'put it on',
    WearFooterNote.gapsHurtScores => 'gaps hurt scores',
    WearFooterNote.outOfRange => 'out of range',
    WearFooterNote.seeYouSoon => 'see you soon',
    WearFooterNote.none => '',
  };

  /// The hero word for each state.
  static String heroWord(StrapWearPageState state) => switch (state) {
    StrapWearPageState.charging => 'Charging',
    StrapWearPageState.offWrist => 'Off wrist',
    StrapWearPageState.partDay => 'Part day',
    StrapWearPageState.noData => 'No data',
    StrapWearPageState.strapAway => 'Unknown',
    _ => 'On wrist',
  };

  /// `20h 40m` or `19h` from a minute count.
  static String duration(int minutes) {
    if (minutes > 0 && minutes < 60) return '${minutes}m';
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return rest == 0 ? '${hours}h' : '${hours}h ${rest}m';
  }

  /// `20h 40m worn`; a dash when unknown.
  static String wornLine(int? minutes) =>
      minutes == null ? dash : '${duration(minutes)} worn';

  /// `Off 2h 10m`.
  static String offLine(int minutes) => 'Off ${duration(minutes)}';

  /// `Full day = 10h+`, from the scoring floor in minutes.
  static String fullDayLine(int minutes) => 'Full day = ${duration(minutes)}+';

  /// `Scores need 10h`, from the scoring floor in minutes.
  static String scoresNeedLine(int minutes) =>
      'Scores need ${duration(minutes)}';

  /// `Needs 10h`, from the scoring floor in minutes.
  static String needsLine(int minutes) => 'Needs ${duration(minutes)}';

  /// The part-day evidence: worn time against the floor, then what filled
  /// the rest of today. `9h worn, 1h short of 10h · Off 7h 20m`.
  static String partDayWhy({
    required int wornMin,
    required int floorMin,
    required int offMin,
    required int chargingMin,
    required int gapMin,
  }) {
    final worn = wornMin < floorMin
        ? '${duration(wornMin)} worn, ${duration(floorMin - wornMin)} short of '
              '${duration(floorMin)}'
        : '${duration(wornMin)} worn';
    return [
      worn,
      if (offMin > 0) 'Off ${duration(offMin)}',
      if (chargingMin > 0) 'Charging ${duration(chargingMin)}',
      if (gapMin > 0) 'No signal ${duration(gapMin)}',
    ].join(separator);
  }

  /// `Since 14:20` from an `HH:mm` segment time, or a dash.
  static String sinceTime(String? time) => time == null ? dash : 'Since $time';

  /// `Saved 12m ago` or the dash for an unknown save time.
  static String savedAgo(Duration? ago) {
    if (ago == null) return dash;
    if (ago.inMinutes < 1) return 'Saved just now';
    if (ago.inMinutes < 60) return 'Saved ${ago.inMinutes}m ago';
    if (ago.inHours < 24) return 'Saved ${ago.inHours}h ago';
    return 'Saved ${ago.inDays}d ago';
  }

  /// `Seen 2h ago`.
  static String seenAgo(Duration? ago) {
    if (ago == null) return dash;
    if (ago.inMinutes < 1) return 'Seen just now';
    if (ago.inMinutes < 60) return 'Seen ${ago.inMinutes}m ago';
    if (ago.inHours < 24) return 'Seen ${ago.inHours}h ago';
    return 'Seen ${ago.inDays}d ago';
  }

  /// `Until 16:10` for the last segment end on the away frame.
  static String untilTime(String? time) => time == null ? dash : 'Until $time';

  /// `Tracking paused since 14:20`.
  static String trackingPausedSince(String? time) =>
      time == null ? 'Tracking paused' : 'Tracking paused since $time';

  /// The hour axis OpenPencil draws under the bars.
  static const List<String> hourAxis = ['00', '06', '12', '18', '23'];

  /// The weekday letters, Monday first.
  static const List<String> weekdayLetters = [
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];
}
