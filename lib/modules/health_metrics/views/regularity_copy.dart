/// Every word and number format on Health metrics › Regularity. OpenPencil's frames
/// for `health-metrics/regularity` carry the text; the controller carries the
/// nights, the index and the band.
abstract final class RegularityCopy {
  // The metric switcher: this row between its two OpenPencil neighbours.
  static const String switcherSleep = 'Sleep';
  static const String switcherRegularity = 'Regularity';
  static const String switcherStress = 'Stress';
  static const List<String> switcher = [
    switcherSleep,
    switcherRegularity,
    switcherStress,
  ];

  // The hero.
  static const String indexCaption = 'REGULARITY \u00b7 LAST 7 NIGHTS';
  static const String monthCaption = 'REGULARITY \u00b7 LAST 30 NIGHTS';
  static const String sixMonthsCaption = 'REGULARITY \u00b7 LAST 6 MONTHS';
  static const String yearCaption = 'REGULARITY \u00b7 LAST 12 MONTHS';
  static const String atLabel = 'AT';
  static const String unit = '/100';

  static String savedCaption(String clock) =>
      'REGULARITY \u00b7 $atLabel $clock';

  // The bed-and-wake card.
  static const String chartCaption = 'BED AND WAKE';
  static const String legendUsual = 'Usual';
  static const String legendAsleep = 'Asleep';
  static const String asleepByPrefix = 'Asleep by ';
  static const String upAtPrefix = 'Up at ';
  static const List<String> axisHours = ['21', '00', '03', '06', '09'];

  static String asleepBy(String clock) => '$asleepByPrefix$clock';

  static String upAt(String clock) => '$upAtPrefix$clock';

  // The range pages (M, 6M, Y).
  static const String byNight = 'BY NIGHT';
  static const String byWeek = 'BY WEEK';
  static const String gapsNights =
      'Blank bars are nights without a regularity score.';
  static const String gapsWeeks =
      'Weekly average score. Blank bars are weeks with none.';
  static const String noScores = 'No regularity scores';
  static const String needsWear = 'Wear the strap overnight to score them.';

  /// `20 of 26 weeks`: the weeks of a 6M or Y range that have a score.
  static String weeksCount(int weeks, int of) => '$weeks of $of weeks';

  // The 30-night card.
  static const String dotsCaption = 'LAST 30 NIGHTS';
  static const String bandRegular = 'Regular';
  static const String bandFair = 'Fair';
  static const String bandIrregular = 'Irregular';

  // The learning pill.

  /// `3 of 5 nights`: the chip a day with too few worn nights draws.
  static String nightsCount(int nights, int of) => '$nights of $of nights';

  /// `Needs 5 nights of wear`: the line under a half-drawn chart.
  static String needsNights(int nights) => 'Needs $nights nights of wear';

  // The notices.
  static const String unavailable = 'Regularity unavailable';

  /// The letters in the chart's 16 px label column, Monday first.
  static const List<String> weekdayInitials = [
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];

  /// The label of a `DateTime.monday` to `DateTime.sunday` row.
  static String weekdayInitial(int? weekday) {
    if (weekday == null || weekday < 1 || weekday > 7) return '';
    return weekdayInitials[weekday - 1];
  }
}
