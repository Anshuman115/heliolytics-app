import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/utils/formatters.dart';

/// The words and number formats of the Workout summary frames.
abstract final class WorkoutSummaryCopy {
  static const String aboutLoad = 'About training load';
  static const String editWorkout = 'Edit workout';
  static const String more = 'More';
  static const String title = 'Workout';
  static const String titleDone = 'Workout done';
  static const String dash = '--';

  /// A value the frame draws as an em dash, e.g. a missing average heart rate.
  static const String noValue = '\u2014';
  static const String minus = '\u2212';
  static const String separator = ' \u00b7 ';
  static const String range = '\u2013';
  static const String arrow = ' \u2192 ';

  static const String distance = 'DISTANCE';
  static const String duration = 'DURATION';
  static const String heartRateChange = 'HEART RATE CHANGE';
  static const String timeToRecover = 'TIME TO RECOVER';
  static const String bpm = 'bpm';
  static const String today = 'Today';

  static const String heartRateDrop = 'HEART RATE DROP';
  static const String bpmInOneMinute = 'bpm in 1 min';
  static const String minuteBefore = '1 min before';
  static const String end = 'end';
  static const String minuteAfter = '1 min after';

  static const String splits = 'SPLITS \u00b7 PER KM';
  static const String tallerIsFaster = 'Taller is faster';

  /// `Fastest km 10 · 6:40`, or every kilometre that shares the best time.
  static String fastestSplit(Iterable<int> kms, int sec) =>
      'Fastest km ${kms.join(', ')}$separator${paceText(sec)}';

  /// A split for a screen reader: `Km 3, 6:40, zone 4`.
  static String splitSpoken({
    required int km,
    required int sec,
    required int? zone,
  }) => 'Km $km, ${paceText(sec)}${zone == null ? '' : ', zone $zone'}';

  /// A heart rate line for a screen reader.
  static String heartRateSpoken({
    required int low,
    required int high,
    required DateTime start,
    required DateTime end,
    required int gaps,
  }) =>
      'Heart rate $low to $high bpm, ${timeRange(start, end)}'
      '${switch (gaps) {
        0 => '',
        1 => ', 1 gap',
        _ => ', $gaps gaps',
      }}';
  static const String routeZones = 'ROUTE \u00b7 ZONES';
  static const String route = 'ROUTE';
  static const String routeFailed = 'Route didn\u2019t load.';
  static const String map = 'Map';
  static const String phoneGps = 'Phone GPS';

  static const String load = 'LOAD';
  static const String usual = 'USUAL';
  static const String trainingEffect = 'TRAINING EFFECT';
  static const String timeInZones = 'TIME IN ZONES';
  static const String editZones = 'Edit zones';

  static const String vs = 'VS';
  static const String avgHr = 'AVG HR';
  static const String pace = 'PACE';

  static const String kcal = 'KCAL';
  static const String kcalUnit = 'kcal';
  static const String estimateUnit = 'est.';
  static const String peak = 'PEAK';
  static const String steps = 'STEPS';
  static const String stepsUnit = 'steps';
  static const String statLowest = 'LOWEST';

  static const String heartRate = 'HEART RATE';
  static const String minimum = 'Min';

  static String minMax(int low, int? high) =>
      high == null ? '$minimum $low' : '$minimum $low${separator}Max $high';

  static String zoneDetail(String range, int percent) =>
      '$range bpm$separator$percent%';

  static String chartLabel(String caption, int bpm) => '$caption $bpm';
  static const String chartMin = 'MIN';
  static const String chartAvg = 'AVG';
  static const String chartMax = 'MAX';
  static const String start = 'START';

  static const String paceOnly = 'Pace only';
  static const String noHeartRate = 'No heart rate';
  static const String syncForDrop = 'Sync your strap to see this';
  static const String notEnoughHeartRate = 'Not enough heart rate';
  static const String heartRateFailed = 'Heart rate didn\u2019t load';
  static const String noZones = 'No zones';

  static const String offline = "You're offline";
  static const String savedCopy = 'Saved copy shown';
  static const String notSavedTitle = 'Not saved yet';
  static const String notSavedBody =
      'This workout is on your phone. It uploads when you\'re online.';
  static const String retry = 'Retry';

  static const String failedTitle = "Workout didn't load";
  static const String failedBody = "The API didn't answer. Try again.";
  static const String tryAgain = 'Try again';
  static const String failedNote = 'nothing to show yet';

  static const String done = 'Done';
  static const String deleteWorkout = 'Delete workout';
  static const String discardCopy = 'Discard phone copy';
  static const String deletedToast = 'Workout deleted';
  static const String undo = 'Undo';
  static const String restoreFailed = 'Couldn\u2019t restore workout';
  static const String close = 'Close';

  static const String sheetCaption = 'LOAD AND EFFECT';
  static const String sheetTitle = 'Effort, then rest.';
  static const String sheetLoadLine = 'Load adds up heart-rate effort.';
  static const String sheetEffectLine = 'Effect scores it from 0 to 5.';
  static const String sheetNote = 'Uses your strap and max HR.';
  static const String gotIt = 'Got it';
  static const List<String> effectScale = [
    'Light',
    'Maintains',
    'Builds',
    'Builds a lot',
    'Overreach',
  ];

  /// The load track's least full scale, as OpenPencil draws it. A larger load
  /// or usual load sets the scale itself.
  static const double loadScale = 16;

  static final DateFormat _dayMonth = DateFormat('EEE d MMM');

  /// `42:18`, or `1:05:20` past an hour.
  static String durationText(int seconds) => formatClockDuration(seconds);

  /// `6.0` for 6000 metres.
  /// The hero distance in the chosen unit, one decimal.
  static String distanceKm(int metres) =>
      distanceInChosenUnit(metres / 1000).toStringAsFixed(1);

  /// `7:03` from seconds per kilometre.
  static String paceText(int secondsPerKm) =>
      '${secondsPerKm ~/ 60}:${(secondsPerKm % 60).toString().padLeft(2, '0')}';

  /// `1,020` and `6,120`.
  static String count(int value) => formatStepCount(value);

  /// `9.6` from the served load in the app's units.
  static String loadText(double load) => load.toStringAsFixed(1);

  /// `18 h`.
  static String hoursText(int value) => '$value h';

  /// `~380` when the calories are an estimate, else the plain count.
  static String caloriesText(int calories, {required bool estimated}) =>
      estimated ? '~${formatStepCount(calories)}' : formatStepCount(calories);

  /// `est.` under estimated calories; `kcal` otherwise.
  static String caloriesUnit({required bool estimated}) =>
      estimated ? estimateUnit : kcalUnit;

  /// `VS FRI 27 NOV` from the compared workout's day.
  static String compareDate(String dayKey) {
    try {
      return _dayMonth.format(dayKeyToDate(dayKey)).toUpperCase();
    } on FormatException {
      return dayKey;
    }
  }

  /// `78 \u2192 62 bpm`.
  static String heartRange(int start, int end) => '$start$arrow$end bpm';

  /// `16m`.
  static String zoneMinutes(int seconds) => '${seconds ~/ 60}m';

  /// `3.4`.
  static String effectText(double effect) => effect.toStringAsFixed(1);

  /// A fall of [bpm] as `\u221224`, a rise (negative [bpm]) as `+3`, else `0`.
  static String dropValue(int bpm) => switch (bpm) {
    > 0 => '$minus$bpm',
    < 0 => '+${-bpm}',
    _ => '0',
  };

  static const String same = 'same';

  /// `0:09 faster` for a pace nine seconds under the compared one.
  static String paceDelta(int seconds) => switch (seconds) {
    0 => same,
    < 0 => '${paceText(-seconds)} faster',
    _ => '${paceText(seconds)} slower',
  };

  /// `4 lower` for an average four beats under the compared one.
  static String heartRateDelta(int bpm) => switch (bpm) {
    0 => same,
    < 0 => '${-bpm} lower',
    _ => '$bpm higher',
  };

  /// `7:10\u20137:52`, the workout's span in IST wall-clock time.
  static String timeRange(DateTime startedAt, DateTime endedAt) {
    final start = istWallClock(startedAt);
    final end = istWallClock(endedAt);
    return '${formatWallClock(start, padHour: false)}$range'
        '${formatWallClock(end, padHour: false)}';
  }

  /// The header line: `Today \u00b7 7:10\u20137:52` on the day the page
  /// opens, `Sun 29 Nov \u00b7 17:30\u201318:22` on an earlier day.
  static String spanText({
    required DateTime startedAt,
    required DateTime endedAt,
    required DateTime now,
  }) {
    final start = istWallClock(startedAt);
    final sameDay = istToday(now: now) == istToday(now: startedAt);
    final prefix = sameDay ? today : _dayMonth.format(start);
    return '$prefix$separator${timeRange(startedAt, endedAt)}';
  }
}
