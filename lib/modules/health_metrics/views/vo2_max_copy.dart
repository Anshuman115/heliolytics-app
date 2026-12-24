import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/vo2_max_day.dart';

/// Every word and number format on Health metrics › VO2 max.
abstract final class Vo2MaxCopy {
  static const List<String> switcher = ['On your feet', 'VO2 max', 'Distance'];

  // The hero.
  static const String unit = 'ml/kg/min';
  static const String noEstimateChip = 'No estimate';
  static const String preparingChip = 'Almost ready';

  static String caption(Vo2MaxOrigin? source) => switch (source) {
    Vo2MaxOrigin.strapWorkout => 'VO2 MAX \u00b7 WORKOUT',
    Vo2MaxOrigin.strapLastValid => "VO2 MAX \u00b7 STRAP'S LAST",
    Vo2MaxOrigin.profile => 'VO2 MAX \u00b7 ESTIMATE',
    null => 'VO2 MAX',
  };

  static String fromWorkout(String? sport, String dayKey) =>
      'From your ${sport ?? 'workout'} on ${day(dayKey)}.';

  static String lastValid(String dayKey) =>
      "Strap's last value, received ${day(dayKey)}. Not a new measurement.";

  static String fromProfile(String dayKey) =>
      'Estimate from your profile as of ${day(dayKey)}. Not measured.';

  /// `41–51`, the profile estimate's range.
  static String range(num low, num high) =>
      '${low.round()}\u2013${high.round()}';

  // The age scale card.
  static String youLabel(int value) => 'You $value';

  // The profile estimate card.
  static const String profileCaption = 'FROM YOUR PROFILE';
  static const String bandLabel = 'Band';
  static const String fitnessAgeLabel = 'Fitness age';
  static const String restingHrLabel = 'Resting heart rate';

  static String estimateRange(num low, num high) =>
      '${range(low, high)} $unit';

  static String asOf(String dayKey) => 'Estimate as of ${day(dayKey)}';

  static String bpm(double value) => '${value.round()} bpm';

  // Why the profile estimate is withheld.
  static String withheld(Vo2MaxWithheld withheld) => switch (withheld.reason) {
    Vo2MaxWithheldReason.needsBirthDate =>
      'Add your birth date to get an estimate from your profile.',
    Vo2MaxWithheldReason.ageOutOfRange =>
      'The estimate from your profile is for ages 20 to 79.',
    Vo2MaxWithheldReason.needsSex =>
      'Add your sex to get an estimate from your profile.',
    Vo2MaxWithheldReason.needsBody =>
      'Add your height and weight to get an estimate from your profile.',
    Vo2MaxWithheldReason.confirmBody =>
      'Check your height and weight, then save. Save even if nothing changed.',
    Vo2MaxWithheldReason.needsActivity =>
      'Say how active you usually are to get an estimate from your profile.',
    Vo2MaxWithheldReason.confirmActivity =>
      'Check how active you usually are, then save. '
          'Save even if nothing changed.',
    Vo2MaxWithheldReason.notApplicable =>
      'No estimate from your profile while pregnant or on beta-blockers.',
    Vo2MaxWithheldReason.preparing => preparing(withheld.have, withheld.need),
    Vo2MaxWithheldReason.notEnoughNights =>
      'Needs resting heart rate from ${withheld.need} nights. '
          '${withheld.have} so far.',
    Vo2MaxWithheldReason.unknown => 'No estimate from your profile right now.',
  };

  static String preparing(int? have, int? need) {
    final count = have == null || need == null ? '' : ', $have of $need';
    return 'Working through your past days$count. This takes a few minutes.';
  }

  /// The button's words for a [reason] the owner can act on, else null.
  static String? action(Vo2MaxWithheldReason reason) => switch (reason) {
    Vo2MaxWithheldReason.needsBirthDate => 'Add birth date',
    Vo2MaxWithheldReason.needsSex => 'Add sex',
    Vo2MaxWithheldReason.needsBody => 'Open profile',
    Vo2MaxWithheldReason.needsActivity => 'Answer',
    Vo2MaxWithheldReason.confirmBody ||
    Vo2MaxWithheldReason.confirmActivity => 'Confirm',
    Vo2MaxWithheldReason.preparing => 'Retry',
    Vo2MaxWithheldReason.ageOutOfRange ||
    Vo2MaxWithheldReason.notApplicable ||
    Vo2MaxWithheldReason.notEnoughNights ||
    Vo2MaxWithheldReason.unknown => null,
  };

  // The workouts card.
  static const String chartCaption = 'From your workouts';

  static String workoutsCount(int count) =>
      count == 1 ? '1 workout' : '$count workouts';

  // The 30-day strip.
  static const String dotsCaption = 'LAST 30 DAYS';
  static const String legendNew = 'New';
  static const String legendCarried = 'Carried';

  // The notices.
  static const String unavailable = 'VO2 max unavailable';
  static const String nothingToShow = 'Nothing to show';
  static const String tryAgain = 'Try again in a moment.';
  static const String cloudIsQuiet = 'cloud is quiet';

  // The sources sheet.
  static const String sourcesTitle = 'Workouts';
  static const String workedOutByStrap = 'Worked out by your strap';
  static const String gotIt = 'Got it';

  /// `Run · 30 Nov`, one row of the sources sheet.
  static String sourceRow(String? sport, String dayKey) =>
      '${sport ?? 'Workout'} \u00b7 ${shortDay(dayKey)}';

  static String sourceValue(double value) => value.toStringAsFixed(1);

  static final DateFormat _day = DateFormat('EEE d MMM');
  static final DateFormat _shortDay = DateFormat('d MMM');
  static final DateFormat _axisDay = DateFormat('MMM d');

  /// `Mon 30 Nov`.
  static String day(String dayKey) => _format(_day, dayKey);

  /// `30 Nov`.
  static String shortDay(String dayKey) => _format(_shortDay, dayKey);

  /// `NOV 30`, one label of the chart axis.
  static String axisLabel(String dayKey) =>
      _format(_axisDay, dayKey).toUpperCase();

  static String _format(DateFormat format, String dayKey) {
    try {
      return format.format(dayKeyToDate(dayKey));
    } on FormatException {
      return dayKey;
    }
  }
}
