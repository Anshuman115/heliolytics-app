import 'package:intl/intl.dart';

import 'package:heliolytics/data/models/goals.dart';

/// The words the Goals sheet draws around its values.
abstract final class GoalsCopy {
  static const String less = 'Less';
  static const String more = 'More';
  static const String title = 'Goals';
  static const String suggestedFromMonth = 'Suggested from your last 30 days';
  static const String cancel = 'Cancel';

  /// An unset goal the server has no suggestion for.
  static const String noValue = '—';

  /// Why Save waits: the goals that still need a number.
  static String setToSave(List<String> names) =>
      'Set ${_joined(names)} to save';

  static String _joined(List<String> names) => names.length < 2
      ? names.join()
      : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
  static const String save = 'Save';
  static const String saving = 'Saving';
  static const String useThese = 'Use these';
  static const String use = 'Use';
  static const String suggested = 'suggested';

  static const String notSaved = 'Goals not saved';
  static const String notSavedReason = "The API didn't answer";
  static const String retry = 'Retry';
  static const String savedToast = 'Goals saved';

  static const String offlineTitle = "You're offline";
  static const String offlineSub = 'Showing saved copy';
  static const String caption = 'GOALS';
  static const String notLoaded = 'Not loaded';
  static const String loadFailed = 'Goals didn\u2019t load.';
  static const String tryAgain = 'Try again';

  /// The row's name: Steps, Sleep, Active hours, Workouts, Calories.
  static String label(GoalKind kind) => switch (kind) {
    GoalKind.steps => 'Steps',
    GoalKind.sleepMin => 'Sleep',
    GoalKind.activeHours => 'Active hours',
    GoalKind.workoutsPerWeek => 'Workouts',
    GoalKind.activeKcal => 'Calories',
  };

  /// The quiet line under a stored value: a day, a night, of 24, a week.
  static String period(GoalKind kind) => switch (kind) {
    GoalKind.steps => 'a day',
    GoalKind.sleepMin => 'a night',
    GoalKind.activeHours => 'of 24',
    GoalKind.workoutsPerWeek => 'a week',
    GoalKind.activeKcal => 'active kcal',
  };

  /// The open row's name, period folded in: Steps a day.
  static String editorLabel(GoalKind kind) => '${label(kind)} ${period(kind)}';

  /// The word after a typed value: steps, hours, workouts, kcal.
  static String typedUnit(GoalKind kind) => switch (kind) {
    GoalKind.steps => 'steps',
    GoalKind.sleepMin => 'hours',
    GoalKind.activeHours => 'hours',
    GoalKind.workoutsPerWeek => 'workouts',
    GoalKind.activeKcal => 'kcal',
  };

  /// A value in its row's own shape.
  static String value(GoalKind kind, int value) => switch (kind) {
    GoalKind.steps || GoalKind.activeKcal => _grouped.format(value),
    GoalKind.sleepMin => _duration(value),
    GoalKind.activeHours || GoalKind.workoutsPerWeek => '$value',
  };

  /// `suggested 450`.
  static String suggestedValue(GoalKind kind, int value) =>
      '$suggested ${GoalsCopy.value(kind, value)}';

  /// The typed field's digits with thousands separators: `60,000`.
  static String typedDigits(int value) => _grouped.format(value);

  /// `step 500`.
  static String step(int step) => 'step $step';

  /// `Max 50,000 steps a day` and its below-minimum twin.
  static String maxNote(GoalKind kind, GoalLimit limit) =>
      'Max ${_bound(kind, limit.max)}';

  static String minNote(GoalKind kind, GoalLimit limit) =>
      'Min ${_bound(kind, limit.min)}';

  static String _bound(GoalKind kind, int value) => switch (kind) {
    GoalKind.steps => '${_grouped.format(value)} steps a day',
    GoalKind.sleepMin => '${_duration(value)} a night',
    GoalKind.activeHours => '$value hours of 24',
    GoalKind.workoutsPerWeek => '$value workouts a week',
    GoalKind.activeKcal => '${_grouped.format(value)} active kcal',
  };

  static final NumberFormat _grouped = NumberFormat.decimalPattern('en_US');

  /// `7h 45m`, or `8h` on the hour.
  static String _duration(int minutes) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return rest == 0 ? '${hours}h' : '${hours}h ${rest}m';
  }
}
