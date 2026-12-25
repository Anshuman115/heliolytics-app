import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/data/models/vo2_max_day.dart';
import 'package:heliolytics/modules/all_metrics/controllers/all_metrics_controller.dart';

/// The words the All metrics screen puts around its numbers.
abstract final class AllMetricsCopy {
  static const String back = 'Back';
  static const String toggleGroups = 'Open or close all groups';
  static const String shift = 'Shift';
  static const String deleteLetter = 'Delete letter';
  static const String title = 'All metrics';

  /// In place of a value that is still being read.
  static const String onTheWay = '\u2026';
  static const String searchHint = 'Search metrics';
  static const String compare = 'Compare';
  static const String yourNormal = 'Your normal';
  static const String groupMatch = 'Group match';

  static const String good = 'Good';
  static const String fair = 'Fair';
  static const String low = 'Low';

  static const String offline = 'Offline';
  static const String retry = 'Retry';
  static const String clearSearch = 'Clear search';
  static const String tryAnotherWord = 'Try another word.';

  static const String couldNotLoad = 'Couldn\u2019t load metrics';
  static const String checkConnection = 'Check your connection.';

  static const String loadingNote = 'fetching your day';
  static const String collapsedNote = 'tap a group to open';
  static const String noResultsNote = 'nothing by that name';

  static const String keyboardSpace = 'space';
  static const String keyboardSearch = 'search';
  static const String keyboardNumbers = '123';
  static const String keyboardLetters = 'ABC';

  static String noResultTitle(String query) =>
      'No metric called \u201c$query\u201d';

  static String savedAgo(int? hours) {
    if (hours == null || hours <= 0) return 'Saved just now';
    return 'Saved $hours h ago';
  }

  static String groupTitle(AllMetricGroup group) => switch (group) {
    AllMetricGroup.recovery => 'Recovery',
    AllMetricGroup.sleep => 'Sleep',
    AllMetricGroup.activity => 'Activity',
    AllMetricGroup.heart => 'Heart',
    AllMetricGroup.body => 'Body',
  };

  static String groupCaption(AllMetricGroup group) =>
      groupTitle(group).toUpperCase();

  static String label(AllMetricId id) => switch (id) {
    AllMetricId.recovery => 'Recovery',
    AllMetricId.strapReadiness => 'Strap readiness',
    AllMetricId.recoveryTime => 'Recovery time',
    AllMetricId.vo2Max => 'VO2 max',
    AllMetricId.sleep => 'Sleep',
    AllMetricId.regularity => 'Regularity',
    AllMetricId.disturbances => 'Disturbances',
    AllMetricId.steps => 'Steps',
    AllMetricId.calories => 'Calories',
    AllMetricId.load => 'Load',
    AllMetricId.distance => 'Distance',
    AllMetricId.floors => 'Floors',
    AllMetricId.onYourFeet => 'On your feet',
    AllMetricId.heartRate => 'Heart rate',
    AllMetricId.restingHr => 'Resting HR',
    AllMetricId.hrv => 'HRV',
    AllMetricId.spo2 => 'SpO2',
    AllMetricId.skinTemp => 'Skin temp',
    AllMetricId.breath => 'Breath',
    AllMetricId.stress => 'Stress',
  };

  /// What the VO2 max number is, so neither reads as measured today.
  static String vo2MaxUnit(Vo2MaxOrigin? source) => switch (source) {
    Vo2MaxOrigin.profile => 'estimate',
    Vo2MaxOrigin.strapLastValid => 'last value',
    Vo2MaxOrigin.strapWorkout || null => '',
  };

  static String unit(AllMetricId id) => switch (id) {
    AllMetricId.recoveryTime => 'h',
    AllMetricId.disturbances => '/h',
    AllMetricId.calories => 'kcal',
    AllMetricId.distance => distanceUnitLabel(),
    AllMetricId.onYourFeet => 'min',
    AllMetricId.heartRate || AllMetricId.restingHr => 'bpm',
    AllMetricId.hrv => 'ms',
    AllMetricId.spo2 => '%',
    AllMetricId.skinTemp => '\u00b0',
    AllMetricId.breath => 'rpm',
    _ => '',
  };
}
