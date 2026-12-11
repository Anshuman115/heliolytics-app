import 'package:heliolytics/app/data/models/active_minutes_day.dart';
import 'package:heliolytics/app/data/models/breathing_day.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/distance_day.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/models/heart_points_day.dart';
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
    required this.energy,
    required this.recoveryTime,
    required this.vo2Max,
    required this.regularity,
    required this.breathing,
    required this.heartPoints,
    required this.activeMinutes,
    required this.distance,
  });

  final String dayKey;

  /// The daily summary, or null when the server has no row for the day.
  final DayMetric? day;
  final EnergyDay energy;

  /// The hours left before the newest workout is recovered from.
  final RecoveryTime recoveryTime;
  final Vo2MaxDay vo2Max;
  final RegularityDay regularity;
  final BreathingDay breathing;
  final HeartPointsDay heartPoints;
  final ActiveMinutesDay activeMinutes;
  final DistanceDay distance;
}
