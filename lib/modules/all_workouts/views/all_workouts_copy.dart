// ignore_for_file: deprecated_member_use

import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/personal_best.dart';
import 'package:heliolytics/modules/all_workouts/controllers/all_workouts_controller.dart';

/// The words, icons and number formats of the All workouts frames.
abstract final class AllWorkoutsCopy {
  static const String addWorkout = 'Add workout';
  static const String title = 'Workouts';
  static const String recordedCaption = 'RECORDED \u00b7 30 DAYS';
  static const String workouts = 'workouts';
  static const String auto = 'Auto';
  static const String loadWord = 'Load';
  static const String dash = '\u2014';
  static const String range = '\u2013';

  /// The empty card's title: a selected sport says it found none of its own.
  static String emptyTitle(AllWorkoutsFilter filter) => switch (filter) {
    AllWorkoutsFilter.all => 'No workouts yet',
    AllWorkoutsFilter.run => 'No runs in 30 days',
    AllWorkoutsFilter.walk => 'No walks in 30 days',
    AllWorkoutsFilter.strength => 'No strength workouts in 30 days',
    AllWorkoutsFilter.yoga => 'No yoga in 30 days',
  };
  static const String emptyBody = "Yours and the strap's show here.";
  static const String startWorkout = 'Start workout';
  static const String addOne = 'Add one';
  static const String emptyNote = 'nothing yet';

  static const String errorTitle = "Workouts didn't load";
  static const String errorBody = "The API didn't answer. Try again.";
  static const String tryAgain = 'Try again';
  static const String errorNote = 'nothing to show yet';

  static const String offlineTitle = "You're offline";
  static const String savedCopy = 'Saved copy shown';
  static const String retry = 'Retry';

  static const String bests = 'PERSONAL BESTS';

  static String bestName(BestKind kind) => switch (kind) {
    BestKind.longestRun => 'Longest run',
    BestKind.fastest1k => 'Fastest 1 km',
    BestKind.fastest5k => 'Fastest 5 km',
    BestKind.fastest10k => 'Fastest 10 km',
    BestKind.heaviestLift => 'Heaviest lift',
    BestKind.mostSteps => 'Most steps',
  };

  static String bestValue(PersonalBest best) => switch (best.kind) {
    BestKind.longestRun => displayDistance(best.value.toDouble()),
    BestKind.fastest1k || BestKind.fastest5k || BestKind.fastest10k =>
      formatClockDuration(best.value.round()),
    BestKind.heaviestLift =>
      '${_weight.format(weightInChosenUnit(best.value.toDouble()))} '
          '${weightUnitLabel()}',
    BestKind.mostSteps => formatStepCount(best.value.round()),
  };

  /// `12 Nov`, with the year when it is not this year's.
  static String bestDay(String dayKey, {required String todayKey}) {
    final format = dayKey.substring(0, 4) == todayKey.substring(0, 4)
        ? _bestDay
        : _bestDayYear;
    return format.format(dayKeyToDate(dayKey));
  }

  static final NumberFormat _weight = NumberFormat('0.#');
  static final DateFormat _bestDay = DateFormat('d MMM');
  static final DateFormat _bestDayYear = DateFormat('d MMM yyyy');

  static final DateFormat _dayMonth = DateFormat('EEE d MMM');

  /// `MON 30 NOV` from the row's day key.
  static String dayCaption(String dayKey) {
    try {
      return _dayMonth.format(dayKeyToDate(dayKey)).toUpperCase();
    } on FormatException {
      return dayKey.toUpperCase();
    }
  }

  /// The hero caption for the selected filter: `RECORDED · 30 DAYS` for All,
  /// `RUNS · 30 DAYS` for Run, and the filter word for the rest.
  static String heroCaption(AllWorkoutsFilter filter) => switch (filter) {
    AllWorkoutsFilter.all => recordedCaption,
    AllWorkoutsFilter.run => 'RUNS \u00b7 30 DAYS',
    _ => '${filter.label.toUpperCase()} \u00b7 30 DAYS',
  };

  /// The hero unit word for the selected filter.
  static String heroUnit(AllWorkoutsFilter filter) => switch (filter) {
    AllWorkoutsFilter.all => workouts,
    AllWorkoutsFilter.run => 'runs',
    AllWorkoutsFilter.walk => 'walks',
    AllWorkoutsFilter.strength => 'strength',
    AllWorkoutsFilter.yoga => 'yoga',
  };

  /// `19:30–20:15` on the IST wall clock.
  static String spanText(ActivityMetric activity) {
    final start = formatWallClock(
      istWallClock(activity.startedAt),
      padHour: false,
    );
    final end = formatWallClock(istWallClock(activity.endedAt), padHour: false);
    return '$start$range$end';
  }

  /// `45:00`, or `1:05:20` past an hour.
  static String durationText(int seconds) => formatClockDuration(seconds);

  /// `Load 9.6`, or `Load —` when the list route sent no load.
  static String loadText(double? value) => value == null
      ? '$loadWord $dash'
      : '$loadWord ${value.toStringAsFixed(1)}';

  /// True when the load against usual is above 1, so the row draws the up
  /// arrow.
  static bool aboveUsual(double? loadVsUsual) =>
      loadVsUsual != null && loadVsUsual > 1;
}
