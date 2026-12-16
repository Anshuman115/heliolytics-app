import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/utils/display_format.dart';

/// Every word and number format on Health metrics › Distance. OpenPencil's frames for
/// `health-metrics/distance` carry the text; the controller carries the
/// metres, the hours, the stride and the strip.
abstract final class DistanceCopy {
  // The metric switcher: this row between its two OpenPencil neighbours.
  static const List<String> switcher = ['VO2 max', 'Distance', 'Load'];

  /// The period tile this row opens on: a single day.
  static const int periodDay = 0;

  // The hero.
  static const String label = 'DISTANCE';
  static const String todayLabel = 'TODAY';
  static const String atLabel = 'AT';

  /// `DISTANCE · TODAY` on IST today, else `DISTANCE · MON 30 NOV` in the
  /// selected day's existing label format.
  static String captionFor(bool isToday, String dayLabel) =>
      isToday ? '$label \u00b7 $todayLabel' : '$label \u00b7 $dayLabel';

  static const String caption = '$label \u00b7 $todayLabel';

  static String savedCaption(String clock) => 'DISTANCE \u00b7 $atLabel $clock';

  static const String chipRouteSteps = 'Route + steps';
  static const String chipEstimated = 'Estimated';

  /// `≈7.9`, the estimated day's number.
  static String estimatedValue(double km) =>
      '\u2248${distanceInChosenUnit(km).toStringAsFixed(1)}';

  // The hourly card.
  static const String chartCaption = 'BY THE HOUR';
  static const String legendRoute = 'Route';
  static const String legendSteps = 'From steps';
  static const List<String> axisHours = ['00', '06', '12', '18', '24'];

  // The three figures under the hours.
  static const String figureRoute = 'ROUTE';
  static const String figureSteps = 'FROM STEPS';
  static const String figureTotal = 'STEPS';

  /// `4.2 km` or `2.6 mi`, from kilometres.
  static String km(double value) {
    final shown = distanceInChosenUnit(value).toStringAsFixed(1);
    return '$shown ${distanceUnitLabel()}';
  }

  // The route row and the picked hour.
  static String pickedTime(String start, String end) => '$start\u2013$end';

  static String routeLine(double km) => '${DistanceCopy.km(km)} \u00b7 route';

  static const String phoneGps = 'Phone GPS';

  // The estimate rows.
  static String fromSteps(int steps) => 'From ${count(steps)} steps';

  static String strideFrom(num heightCm) =>
      'Stride from your ${displayHeight(heightCm.toDouble())}';

  static const String carryPhone = 'Carry your phone for routes';

  // The 30-day strip.
  static const String dotsCaption = 'LAST 30 DAYS';
  static const String legendLong = 'Long';
  static const String legendUsual = 'Usual';
  static const String legendShort = 'Short';

  // The notices.
  static const String unavailable = 'Distance unavailable';
  static const String nothingToShow = 'Nothing to show';
  static const String tryAgain = 'Try again in a moment.';
  static const String cloudIsQuiet = 'cloud is quiet';

  static final NumberFormat _grouped = NumberFormat.decimalPattern('en_US');

  /// `11,240`, the step count OpenPencil writes.
  static String count(int value) => _grouped.format(value);
}
