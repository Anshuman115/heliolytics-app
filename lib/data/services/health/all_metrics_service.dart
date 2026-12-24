import 'package:heliolytics/data/models/active_minutes_day.dart';
import 'package:heliolytics/data/models/all_metrics_day.dart';
import 'package:heliolytics/data/models/breathing_day.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/distance_day.dart';
import 'package:heliolytics/data/models/energy.dart';
import 'package:heliolytics/data/models/floors_day.dart';
import 'package:heliolytics/data/models/heart_points_day.dart';
import 'package:heliolytics/data/models/on_your_feet_day.dart';
import 'package:heliolytics/data/models/recovery_time.dart';
import 'package:heliolytics/data/models/regularity_day.dart';
import 'package:heliolytics/data/models/vo2_max_day.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/energy_service.dart';
import 'package:heliolytics/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/data/services/health/recovery_time_service.dart';

/// The All metrics list's data: one daily summary plus the metric detail
/// reads the summary does not carry.
///
/// Every value is read for the same day and all reads run together; a failed
/// read fails the day instead of showing a partly filled list. The one
/// exception is a detail route this server does not serve yet (a bare 404,
/// the same test the fixture rule uses): its rows show no value, so the
/// served rows stay reachable. Energy is ticket 048's route and recovery time
/// is ticket 037's route; both are reused rather than read again here.
class AllMetricsService {
  AllMetricsService({
    required DailyMetricsService dailyMetrics,
    required EnergyService energy,
    required RecoveryTimeService recoveryTime,
    required HealthMetricsService healthMetrics,
  }) : _dailyMetrics = dailyMetrics,
       _energy = energy,
       _recoveryTime = recoveryTime,
       _healthMetrics = healthMetrics;

  final DailyMetricsService _dailyMetrics;
  final EnergyService _energy;
  final RecoveryTimeService _recoveryTime;
  final HealthMetricsService _healthMetrics;

  /// The day with its daily summary alone, which holds half the rows. It
  /// shares [fetchDay]'s own request for the summary, so the page can draw it
  /// first. Null when the server has no row for the day.
  Future<AllMetricsDay?> fetchSummary(String dayKey) async {
    final day = await _dailyMetrics.fetchDay(dayKey);
    if (day == null) return null;
    return AllMetricsDay(
      dayKey: dayKey,
      day: day,
      regularity: RegularityDay(dayKey: dayKey),
      breathing: BreathingDay(dayKey: dayKey),
    );
  }

  Future<AllMetricsDay> fetchDay(String dayKey) async {
    final responses = await Future.wait<Object?>([
      _dailyMetrics.fetchDay(dayKey),
      unlessUnserved<EnergyDay?>(
        () => _energy.fetchDay(dayKey, allowFixture: false),
        null,
      ),
      _recoveryTime.fetchDay(dayKey),
      unlessUnserved<Vo2MaxDay?>(
        () => _healthMetrics.fetchVo2Max(dayKey, allowFixture: false),
        null,
      ),
      unlessUnserved(
        () => _healthMetrics.fetchRegularity(dayKey),
        RegularityDay(dayKey: dayKey),
      ),
      unlessUnserved(
        () => _healthMetrics.fetchBreathing(dayKey),
        BreathingDay(dayKey: dayKey),
      ),
      unlessUnserved<HeartPointsDay?>(
        () => _healthMetrics.fetchHeartPoints(dayKey, allowFixture: false),
        null,
      ),
      unlessUnserved<ActiveMinutesDay?>(
        () => _healthMetrics.fetchActiveMinutes(dayKey, allowFixture: false),
        null,
      ),
      _healthMetrics.fetchDistance(dayKey),
      _healthMetrics.fetchFloors(dayKey),
      _healthMetrics.fetchOnYourFeet(dayKey),
    ], eagerError: true);

    return AllMetricsDay(
      dayKey: dayKey,
      day: responses[0] as DayMetric?,
      energy: responses[1] as EnergyDay?,
      recoveryTime: responses[2] as RecoveryTime?,
      vo2Max: responses[3] as Vo2MaxDay?,
      regularity: responses[4] as RegularityDay,
      breathing: responses[5] as BreathingDay,
      heartPoints: responses[6] as HeartPointsDay?,
      activeMinutes: responses[7] as ActiveMinutesDay?,
      distance: responses[8] as DistanceDay?,
      floors: responses[9] as FloorsDay?,
      onYourFeet: responses[10] as OnYourFeetDay?,
    );
  }
}
