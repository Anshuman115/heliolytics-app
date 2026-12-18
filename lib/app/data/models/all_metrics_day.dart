import 'package:heliolytics/app/data/models/active_minutes_day.dart';
import 'package:heliolytics/app/data/models/breathing_day.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/distance_day.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/models/floors_day.dart';
import 'package:heliolytics/app/data/models/heart_points_day.dart';
import 'package:heliolytics/app/data/models/on_your_feet_day.dart';
import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/models/vo2_max_day.dart';

/// Every value the All metrics list draws for one day.
///
/// The daily summary carries the values the server already serves on
/// `/api/daily-metrics`; each detail object carries one metric the app does
/// not get from that route yet. Energy and recovery time are ticket 048's and
/// ticket 037's routes, reused here.
class AllMetricsDay {
  const AllMetricsDay({
    required this.dayKey,
    required this.day,
    this.energy,
    this.recoveryTime,
    this.vo2Max,
    required this.regularity,
    required this.breathing,
    this.heartPoints,
    this.activeMinutes,
    this.distance,
    this.floors,
    this.onYourFeet,
  });

  final String dayKey;

  /// The daily summary, or null when the server has no row for the day.
  final DayMetric? day;

  /// Null means the server does not serve that route yet.
  final EnergyDay? energy;

  /// The hours left before the newest workout is recovered from.
  ///
  /// Null means the server does not serve that route yet.
  final RecoveryTime? recoveryTime;

  /// Null means the server does not serve that route yet.
  final Vo2MaxDay? vo2Max;
  final RegularityDay regularity;
  final BreathingDay breathing;

  /// Null means the server does not serve that route yet.
  final HeartPointsDay? heartPoints;

  /// Null means the server does not serve that route yet.
  final ActiveMinutesDay? activeMinutes;

  /// Null means the server does not serve that route yet.
  final DistanceDay? distance;

  /// Null means the server does not serve that route yet.
  final FloorsDay? floors;

  /// Null means the server does not serve that route yet.
  final OnYourFeetDay? onYourFeet;
}
