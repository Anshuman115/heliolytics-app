import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/utils/formatters.dart';

/// The words and number formats of the Workout summary frames.
abstract final class WorkoutSummaryCopy {
  static const String aboutLoad = 'About training load';
  static const String editWorkout = 'Edit workout';
  static const String title = 'Workout';
  static const String titleDone = 'Workout done';
  static const String dash = '--';

  /// A value the frame draws as an em dash, e.g. a missing average heart rate.
  static const String noValue = '\u2014';
  static const String minus = '\u2212';
  static const String separator = ' \u00b7 ';
  static const String range = '\u2013';
  static const String arrow = ' \u2192 ';
  static const String times = ' \u00d7 ';
  static const String dot = ' \u00b7 ';

  static const String distance = 'DISTANCE';
  static const String duration = 'DURATION';
  static const String lifted = 'LIFTED';
  static const String rounds = 'ROUNDS';
  static const String heartSettled = 'HEART SETTLED';
  static const String timeToRecover = 'TIME TO RECOVER';
  static const String hours = 'hours';
  static const String roundsUnit = 'rounds';
  static const String bpm = 'bpm';
  static const String justNow = 'Just now';

  static const String heartRateDrop = 'HEART RATE DROP';
  static const String bpmInOneMinute = 'bpm in 1 min';
  static const String minuteBefore = '1 min before';
  static const String end = 'end';
  static const String minutesAfter = '2 min after';

  static const String splits = 'SPLITS \u00b7 PER KM';
  static const String climb = 'Climb';
  static const String routeZones = 'ROUTE \u00b7 ZONES';
  static const String route = 'ROUTE';
  static const String routeFailed = 'Route didn\u2019t load.';
  static const String map = 'Map';
  static const String phoneGps = 'Phone GPS';

  static const String load = 'LOAD';
  static const String usual = 'USUAL';
  static const String trainingEffect = 'TRAINING EFFECT';
  static const String vo2Max = 'VO2 MAX';
  static const String vo2Unit = 'ml/kg/min';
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
  static const String climbUnit = 'm up';
  static const String statClimb = 'CLIMB';
  static const String statSets = 'SETS';
  static const String statSetsUnit = 'done';
  static const String statRest = 'REST';
  static const String restUnit = 's';
  static const String statLowest = 'LOWEST';
  static const String statBreath = 'BREATH';
  static const String breathUnit = 'rpm';

  static const String sets = 'SETS';
  static const String skipped = 'skipped';
  static const String restAfterSets = 'REST AFTER SETS';
  static const String restCaption = 'avg to drop under 110 bpm';
  static const String eachRound = 'EACH ROUND';
  static const String peakBpm = 'Peak bpm';
  static const String recoveryPerRest = 'RECOVERY PER REST';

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
  static const String mindfulThisWeek = 'MINDFUL THIS WEEK';
  static const String thisWeek = 'THIS WEEK';
  static const String recoveryClock = 'RECOVERY CLOCK';
  static const String hoursToGo = 'Hours to go';
  static const String takeItEasy = 'Take it easy';
  static const String hardEffort = 'Hard effort';
  static const String aboveUsual = 'Above usual';

  static const String paceOnly = 'Pace only';
  static const String noHeartRate = 'No heart rate';
  static const String why = 'Why';
  static const String noHeartRateAfter = 'No heart rate after the end';
  static const String notEnoughHeartRate = 'Not enough heart rate';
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
  static const String discardCopy = 'Discard copy';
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

  /// `16k` for 16000 steps; the plain count below ten thousand.
  static String compactCount(int value) =>
      value >= 10000 ? '${(value / 1000).round()}k' : formatStepCount(value);

  /// `9.6` from the served load in the app's units.
  static String loadText(double load) => load.toStringAsFixed(1);

  /// `18 h`.
  static String hoursText(int value) => '$value h';

  /// `3,320` for a lifted total.
  static String liftedText(double kg) =>
      formatStepCount(weightInChosenUnit(kg).round());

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

  /// `3 sessions`.
  static String weekSessionsText(int count) =>
      '$count ${count == 1 ? 'session' : 'sessions'}';

  /// `3 \u00d7 8 \u00b7 60 kg`, or the parts the sets carry.
  static String setsText({required int count, int? reps, double? kg}) {
    final shape = reps == null ? '$count sets' : '$count$times$reps';
    if (kg == null) return shape;
    final shown = weightInChosenUnit(kg);
    final weight = shown == shown.roundToDouble()
        ? shown.round().toString()
        : shown.toStringAsFixed(1);
    return '$shape$dot$weight ${weightUnitLabel()}';
  }

  /// `8 of 9 done`.
  static String setsDone(int done, int total) => '$done of $total done';

  /// `Round 6 was your hardest.`
  static String hardestRound(int round) => 'Round $round was your hardest.';

  /// `40 s work \u00b7 20 s rest`.
  static String workRest(int work, int rest) => '$work s work$dot$rest s rest';

  /// `Avg \u221214 bpm`.
  static String averageDrop(int bpm) => 'Avg $minus$bpm bpm';

  /// `78 \u2192 62 bpm`.
  static String heartRange(int start, int end) => '$start$arrow$end bpm';

  /// `3 of 4`.
  static String mindfulPair(int done, int total) => '$done of $total';

  /// `16m`.
  static String zoneMinutes(int seconds) => '${seconds ~/ 60}m';

  /// `3.4 \u00b7 Builds`; the word is the server's and is dropped when absent.
  static String effectText(double effect, String? label) {
    final value = effect.toStringAsFixed(1);
    return label == null ? value : '$value$separator$label';
  }

  /// `\u221224`.
  static String dropValue(int bpm) => '$minus$bpm';

  /// `0:09` for a pace move of nine seconds.
  static String paceDelta(int seconds) => paceText(seconds.abs());

  /// `7:10\u20137:52`, the workout's span in IST wall-clock time.
  static String timeRange(DateTime startedAt, DateTime endedAt) {
    final start = istWallClock(startedAt);
    final end = istWallClock(endedAt);
    return '${formatWallClock(start, padHour: false)}$range'
        '${formatWallClock(end, padHour: false)}';
  }

  /// The header line: `Just now \u00b7 7:10\u20137:52` on the day the page
  /// opens, `Sun 29 Nov \u00b7 17:30\u201318:22` on an earlier day.
  static String spanText({
    required DateTime startedAt,
    required DateTime endedAt,
    required DateTime now,
  }) {
    final start = istWallClock(startedAt);
    final sameDay = istToday(now: now) == istToday(now: startedAt);
    final prefix = sameDay ? justNow : _dayMonth.format(start);
    return '$prefix$separator${timeRange(startedAt, endedAt)}';
  }
}
