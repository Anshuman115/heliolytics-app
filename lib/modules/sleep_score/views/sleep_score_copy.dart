import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_score.dart';

/// The words the What shaped the score screen puts around its numbers.
abstract final class SleepScoreCopy {
  static const String title = 'Sleep score';
  static const String whatShapedIt = 'WHAT SHAPED IT';
  static const String readingTheNight = 'READING THE NIGHT';
  static const String loading = 'loading';
  static const String noScore = 'No score';
  static const String noRating = 'no rating';
  static const String noScoreThisNight = 'No score for this night';
  static const String noNightSleep = 'No night sleep recorded';
  static const String detailNote = 'fewer wakes, higher score';
  static const String editedNightTitle = 'No score for an edited night';
  static const String editedNightBody =
      "Scores use the strap's own times. Use the strap's times to get it back.";
  static const String noNightFound = 'No night found';
  static const String noReading = 'No reading';
  static const String dash = '\u2013';
  static const String adjustTimes = 'Adjust times';
  static const String delete = 'Delete';
  static const String awakeAfterSleep = 'awake after falling asleep';
  static const String awakeAfterSleepCaption = 'AWAKE AFTER SLEEP';
  static const String hourAxisStart = '0h';
  static const String hourAxisEnd = '9h';
  static const String minuteAxisStart = '0m';
  static const String minuteAxisEnd = '60m';
  static const String couldNotLoad = 'Could not load';
  static const String scoreDidNotArrive = "Sleep score didn't arrive.";
  static const String retry = 'Retry';

  static const String asleepKey = 'asleep';
  static const String awakeKey = 'awakeAfterOnset';
  static const String asleepLabel = 'Time asleep';
  static const String awakeLabel = 'Staying asleep';

  static final DateFormat _day = DateFormat('EEE d MMM');

  static String day(String dayKey) => _day.format(dayKeyToDate(dayKey));

  static String dayCaption(String dayKey) => day(dayKey).toUpperCase();

  static String band(ReadinessBand band) => switch (band) {
    ReadinessBand.good => 'Good',
    ReadinessBand.fair => 'Fair',
    ReadinessBand.low => 'Low',
  };

  static String rating(SleepFactorRating rating) => switch (rating) {
    SleepFactorRating.helping => 'Helping',
    SleepFactorRating.onTrack => 'On track',
    SleepFactorRating.holdingBackALittle => 'Holding back a little',
    SleepFactorRating.holdingBack => 'Holding back',
  };

  /// `4 wake-ups`, the served count of the night's wakes.
  static String wakeUps(int count) =>
      count == 1 ? '1 wake-up' : '$count wake-ups';

  /// `Sleep score 86`, the big number read aloud.
  static String scoreSpoken(int? score) =>
      'Sleep score ${score ?? 'not available'}';

  /// `Woke at 00:48, 02:48`, the times under the strip read aloud.
  static String wokeAt(Iterable<String> clocks) =>
      'Woke at ${clocks.join(', ')}';

  /// The factor's value line under its rating.
  static String factorValue(SleepScoreFactor factor) {
    final value = factor.value;
    if (value == null) return noReading;
    if (factor.key == awakeKey) return '${value}m $awakeAfterSleep';
    final need = factor.need;
    if (need == null) return hoursMinutes(value);
    return '${hoursMinutes(value)} of ${hoursMinutes(need)}';
  }

  /// The line under the detail hero.
  static String factorLine(SleepScoreFactor factor) =>
      factor.key == awakeKey ? awakeAfterSleep : (factor.label ?? '');

  /// The detail hero's value, e.g. `40m` or `7h 46m`.
  static String duration(int minutes) =>
      minutes < 60 ? '${minutes}m' : hoursMinutes(minutes);

  /// The number each rating fills on the four-dot scale.
  static int ratingDots(SleepFactorRating? rating) => switch (rating) {
    SleepFactorRating.helping => 4,
    SleepFactorRating.onTrack => 3,
    SleepFactorRating.holdingBackALittle => 2,
    SleepFactorRating.holdingBack => 1,
    null => 0,
  };

  /// The awake-minute bound of one rung on the staying asleep scale.
  static String rung(
    SleepFactorRating rating,
    SleepScoreAwakeThresholds thresholds,
  ) {
    final helping = thresholds.helpingMaxMin;
    final onTrack = thresholds.onTrackMaxMin;
    final holding = thresholds.holdingBackMaxMin;
    return switch (rating) {
      SleepFactorRating.helping => helping == null ? '' : 'under ${helping}m',
      SleepFactorRating.onTrack => onTrack == null ? '' : 'to ${onTrack}m',
      SleepFactorRating.holdingBackALittle =>
        holding == null ? '' : 'to ${holding}m',
      SleepFactorRating.holdingBack =>
        holding == null ? '' : 'over ${holding}m',
    };
  }

  static String hoursMinutes(int minutes) =>
      '${minutes ~/ 60}h ${(minutes % 60).toString().padLeft(2, '0')}m';
}
