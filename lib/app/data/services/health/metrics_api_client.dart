import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/temp_sample.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';

/// Client for the C3 read routes. Every request is signed per C5.
class MetricsApiClient {
  MetricsApiClient(
    ApiConfigStorage config, {
    Dio? dio,
    ApiEndpointPolicy? policy,
    RequestSigner? signer,
  }) : _series = MetricSeriesService(
         config,
         dio: dio,
         policy: policy,
         signer: signer,
       ),
       _dailyMetrics = DailyMetricsService(
         config,
         dio: dio,
         policy: policy,
         signer: signer,
       ),
       _sleep = SleepService(config, dio: dio, policy: policy, signer: signer),
       _activities = ActivitiesService(
         config,
         dio: dio,
         policy: policy,
         signer: signer,
       );

  static const int maxSummaryDays = DailyMetricsService.maxSummaryDays;

  final MetricSeriesService _series;
  final DailyMetricsService _dailyMetrics;
  final SleepService _sleep;
  final ActivitiesService _activities;

  Future<List<DayMetric>> fetchDaysBetween({
    required String from,
    required String to,
  }) {
    return _dailyMetrics.fetchRange(from: from, to: to);
  }

  Future<List<HealthSample>> fetchSeriesForDay(String dayKey) {
    return _series.fetchSeriesForDay(dayKey);
  }

  Future<List<HeartRateSample>> fetchHeartRateForDay(String dayKey) {
    return _series.fetchHeartRateForDay(dayKey);
  }

  Future<List<TempSample>> fetchTemperatureForDay(String dayKey) {
    return _series.fetchTemperatureForDay(dayKey);
  }

  Future<void> testConnection() async {
    await _dailyMetrics.fetchDay(dayKeyFor(istToday()));
  }

  /// Loads exactly the three endpoints the selected day needs.
  Future<DayBundle> fetchDayBundle(String dayKey) async {
    final responses = await Future.wait<Object?>([
      _dailyMetrics.fetchDay(dayKey),
      _sleep.fetchDay(dayKey),
      _activities.fetchDay(dayKey),
    ], eagerError: true);

    return DayBundle(
      day: responses[0] as DayMetric?,
      sleep: responses[1] as SleepDay?,
      activities: responses[2] as List<ActivityMetric>,
    );
  }
}

final metricsApiClientProvider = Provider<MetricsApiClient>((ref) {
  return MetricsApiClient(ref.watch(apiConfigStorageProvider));
});
