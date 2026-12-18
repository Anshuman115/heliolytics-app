// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/utils/display_format.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/modules/all_workouts/controllers/all_workouts_controller.dart';

/// The words, icons and number formats of the All workouts frames.
abstract final class AllWorkoutsCopy {
  static const String title = 'Workouts';
  static const String recordedCaption = 'RECORDED \u00b7 30 DAYS';
  static const String workouts = 'workouts';
  static const String auto = 'Auto';
  static const String loadWord = 'Load';
  static const String dash = '\u2014';
  static const String range = '\u2013';

  static const String emptyTitle = 'No workouts yet';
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

  /// The sport tile icon OpenPencil draws for a served row.
  static IconData iconFor(ActivityMetric activity) {
    final sport = activity.sport;
    final name = activity.title.toLowerCase();
    if (sport?.id == 'yoga' ||
        name.contains('yoga') ||
        name.contains('pilates')) {
      return TdIcons.flower2;
    }
    if (name.contains('medit') ||
        name.contains('breath') ||
        sport?.family == SportFamily.mindBody) {
      return TdIcons.leaf;
    }
    if (name.contains('walk') ||
        sport?.id == 'walk' ||
        sport?.id == 'indoor_walk') {
      return TdIcons.personStanding;
    }
    if (name.contains('strength') ||
        name.contains('weight') ||
        sport?.id == 'strength') {
      return TdIcons.dumbbell;
    }
    return TdIcons.footprints;
  }
}
