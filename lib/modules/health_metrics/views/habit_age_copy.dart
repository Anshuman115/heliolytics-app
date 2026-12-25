import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/habit_age_week.dart';

/// Every word and number format on Health metrics › Habit Age.
abstract final class HabitAgeCopy {
  static const String about = 'About habit age';
  static const String title = 'Habit Age';
  static const String caption = 'HABIT AGE';

  // Hero.
  static const String unit = 'years';
  static const String earlyChip = 'Early estimate';
  static const String estimateLine =
      'An estimate from your habits. Not a medical or biological age.';
  static const String savedCopyNote = 'saved copy';
  static const String estimateNote = 'an estimate, not a verdict';
  static const String learningNote = 'learning you';
  static const String buildingChip = 'Your age for now';
  static const String notEnoughDataChip = 'Not enough data';
  static const String needsProfileChip = 'Needs a profile';
  static const String noEstimateChip = 'No estimate';
  static const String preparingChip = 'Almost ready';
  static const String failedCaption = '\u2014';

  /// `Likely 30–33`: the likely range, whole years.
  static String likelyRange(int low, int high) => 'Likely $low\u2013$high';

  /// `You, 34`: the user's age against the estimate.
  static String youAge(int age) => 'You, $age';

  /// The whole years moved since the Sunday before.
  static String change(int years) {
    if (years == 0) return 'Same as last week';
    final count = years.abs();
    final unit = count == 1 ? 'year' : 'years';
    return '$count $unit ${years < 0 ? 'younger' : 'older'} than last week';
  }

  static String nextUpdate(String dayKey) => 'Next update ${day(dayKey)}';

  static String firstEstimate(String dayKey) =>
      'First estimate from ${day(dayKey)}';

  // Pace card.
  static const String paceCaption = 'PACE OF AGING';
  static const String paceSlower = 'Slower';
  static const String paceSame = 'Same';
  static const String paceFaster = 'Faster';

  /// `Slower · 0.8x`: the pace word and its figure.
  static String pace(String word, double pace) =>
      '$word$_dot${_signedTenths(pace)}x';

  static const String paceNoteSlower = 'A little slower lately.';
  static const String paceNoteSame = 'Holding steady lately.';
  static const String paceNoteFaster = 'A little faster lately.';

  /// The scale is fixed from −1x to 3x; only the marker moves.
  static const List<String> paceTicks = ['\u22121x', '1x', '3x'];

  // Habits card.
  static const String habitsCaption = 'WHAT MOVES IT';
  static const String habitNoChange = 'no change';
  static const String habitNoData = 'no data';
  static const String capped =
      'Some effects reached a limit, so they may not add up.';

  static String habitsWindow(int days) => '$days days';

  static String typical(String value) => 'Typical $value';

  /// `−1.0 y`, `no change` for a habit that adds nothing, or `no data`.
  static String habitEffect(double? years) {
    if (years == null) return habitNoData;
    if (years.abs() < 0.05) return habitNoChange;
    final sign = years > 0 ? '+' : '';
    return '$sign${_signedTenths(years)} y';
  }

  static String needsWorkouts(int have, int need) =>
      'Needs $need workouts with a strap VO2 value. $have so far.';

  // Building.
  static const String wearCaption = 'DAYS OF DATA';

  static String wearCount(int have, int need) => '$have of $need';

  // Why the estimate is withheld.
  static const String withheldCaption = "WHAT'S MISSING";
  static const String preparingCaption = 'GETTING READY';

  static String withheld(HabitAgeWithheld withheld) => switch (withheld
      .reason) {
    HabitAgeWithheldReason.needsBirthDate =>
      'Add your birth date to get your Habit Age.',
    HabitAgeWithheldReason.ageOutOfRange => 'Habit Age is for ages 20 to 79.',
    HabitAgeWithheldReason.needsSex => 'Add your sex to get your Habit Age.',
    HabitAgeWithheldReason.notApplicable =>
      'No Habit Age while pregnant or on beta-blockers.',
    HabitAgeWithheldReason.preparing => preparing(withheld.have, withheld.need),
    HabitAgeWithheldReason.building =>
      'Still learning your habits. Needs ${withheld.need} days of data, '
          '${withheld.have} so far.',
    HabitAgeWithheldReason.notEnoughRestingHr =>
      'Needs resting heart rate from ${withheld.need} nights. '
          '${withheld.have} so far.',
    HabitAgeWithheldReason.notEnoughSteps =>
      'Needs steps from ${withheld.need} days. ${withheld.have} so far.',
    HabitAgeWithheldReason.notEnoughRegularity =>
      'Needs ${withheld.need} weeks of sleep timing. ${withheld.have} so far.',
    HabitAgeWithheldReason.notEnoughSleep =>
      'Needs ${withheld.need} nights of sleep. ${withheld.have} so far.',
    HabitAgeWithheldReason.unknown => 'No Habit Age right now.',
  };

  static String preparing(int? have, int? need) {
    final count = have == null || need == null ? '' : ', $have of $need';
    return 'Working through your past days$count. This takes a few minutes.';
  }

  static String chip(HabitAgeWithheldReason reason) => switch (reason) {
    HabitAgeWithheldReason.needsBirthDate ||
    HabitAgeWithheldReason.needsSex => needsProfileChip,
    HabitAgeWithheldReason.ageOutOfRange ||
    HabitAgeWithheldReason.notApplicable ||
    HabitAgeWithheldReason.unknown => noEstimateChip,
    HabitAgeWithheldReason.preparing => preparingChip,
    HabitAgeWithheldReason.building => buildingChip,
    HabitAgeWithheldReason.notEnoughRestingHr ||
    HabitAgeWithheldReason.notEnoughSteps ||
    HabitAgeWithheldReason.notEnoughRegularity ||
    HabitAgeWithheldReason.notEnoughSleep => notEnoughDataChip,
  };

  /// The button's words for a [reason] the owner can act on, else null.
  static String? action(HabitAgeWithheldReason reason) => switch (reason) {
    HabitAgeWithheldReason.needsBirthDate => 'Add birth date',
    HabitAgeWithheldReason.needsSex => 'Add sex',
    HabitAgeWithheldReason.preparing => 'Retry',
    _ => null,
  };

  // Failed.
  static const String failedTitle = "Couldn't load";
  static const String failedSubtitle = title;
  static const String nothingToShow = 'Nothing to show.';
  static const String checkConnection = 'check your connection';

  // Offline.
  static const String offlineTitle = "You're offline";

  static String savedCopy(String clock) => 'Saved copy$_dot$clock';

  // Info sheet.
  static const String younger = 'Younger';
  static const String yourAge = 'Your age';
  static const String older = 'Older';
  static const String whatItIs = 'WHAT IT IS';
  static const String whatItIsBody = 'An estimate from six habits.';
  static const String howItWorks = 'HOW IT WORKS';
  static const String howItWorksBody = 'Six months of wear, weekly.';
  static const String gotIt = 'Got it';

  static const String _dot = ' \u00b7 ';
  static const String _minus = '\u2212';

  /// The true minus sign OpenPencil uses before a negative effect.
  static String _signedTenths(double value) {
    final text = value.abs().toStringAsFixed(1);
    return value < 0 ? '$_minus$text' : text;
  }

  static final DateFormat _day = DateFormat('EEE d MMM');

  /// `Sun 20 Dec`.
  static String day(String dayKey) {
    try {
      return _day.format(dayKeyToDate(dayKey));
    } on FormatException {
      return dayKey;
    }
  }
}
