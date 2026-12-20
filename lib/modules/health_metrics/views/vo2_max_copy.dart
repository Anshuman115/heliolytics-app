import 'package:intl/intl.dart';

/// Every word and number format on Health metrics › VO2 max. OpenPencil's frames for
/// `health-metrics/vo2-max` carry the text; the controller carries the value,
/// the band, the scale, the runs and the strip.
abstract final class Vo2MaxCopy {
  // The metric switcher: this row between its two OpenPencil neighbours.
  static const List<String> switcher = ['Active min', 'VO2 max', 'Distance'];

  /// The period tile this row opens on: the month behind the estimate.
  static const int periodMonth = 2;

  // The hero.
  static const String caption = 'VO2 MAX \u00b7 LATEST';
  static const String unit = 'ml/kg/min';

  /// `Good for 34`, the band chip beside the number.
  static String goodFor(int age) => 'Good for $age';

  static const String addAge = 'Add age';
  static const String noEstimateChip = 'No estimate';
  static const String youPrefix = 'You ';

  // The age scale card.
  static String youLabel(int value) => '$youPrefix$value';

  // The runs card.
  static const String chartCaption = 'From your runs';

  /// `4 runs`, the count beside the row label.
  static String runsCount(int count) => count == 1 ? '1 run' : '$count runs';

  // The 30-day strip.
  static const String dotsCaption = 'LAST 30 DAYS';
  static const String legendNew = 'New';
  static const String legendCarried = 'Carried';

  // The notices.
  static const String unavailable = 'VO2 max unavailable';
  static const String nothingToShow = 'Nothing to show';
  static const String tryAgain = 'Try again in a moment.';
  static const String cloudIsQuiet = 'cloud is quiet';

  // The no-estimate placeholder.
  static const String afterARun = 'After a run or brisk walk';
  static const String carryPhoneForPace = 'Carry your phone for pace.';

  // The needs-profile rows.
  static const String addBirthDate = 'Add your birth date';
  static const String addBirthDateSub = 'To place you for your age';
  static const String addSex = 'Add your sex';
  static const String addSexSub = 'To place your bands';
  static const String profile = 'Profile';

  // The sources sheet.
  static const String sourcesTitle = 'Sources';
  static const String heartRateAgainstPace = 'Heart rate against pace';
  static const String paceNeedsGps = "Pace needs your phone's GPS";
  static const String gotIt = 'Got it';

  static String sheetCaption(int value) => 'VO2 MAX \u00b7 $value';

  /// `Run · 30 Nov`, one row of the sources sheet.
  static String sourceRow(String sport, String day) => '$sport \u00b7 $day';

  static String sourceValue(num? value) =>
      value == null ? '' : value.toStringAsFixed(1);

  static final DateFormat _sourceDay = DateFormat('d MMM');
  static final DateFormat _axisDay = DateFormat('MMM d');

  /// `30 Nov`, the day part of a source row.
  static String sourceDay(DateTime date) => _sourceDay.format(date);

  /// `NOV 30`, one label of the chart axis.
  static String axisLabel(DateTime date) => _axisDay.format(date).toUpperCase();
}
