import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/models/activity_metric.dart';
import 'package:heliolytics/models/day_bundle.dart';
import 'package:heliolytics/models/day_metric.dart';
import 'package:heliolytics/models/sleep_day.dart';
import 'package:heliolytics/health/data/health_sample.dart';
import 'package:heliolytics/health/data/hr_sample.dart';
import 'package:heliolytics/health/data/temp_sample.dart';
import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/api/api_dio.dart';
import 'package:heliolytics/api/api_endpoint_policy.dart';
import 'package:heliolytics/api/metrics_api_transport.dart';
import 'package:heliolytics/services/api_exception.dart';
import 'package:heliolytics/api/request_signer.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/services/activities_service.dart';
import 'package:heliolytics/services/daily_metrics_service.dart';
import 'package:heliolytics/services/sleep_service.dart';

/// Client for the C3 read routes. Every request is signed per C5.
class MetricsApiClient {
  MetricsApiClient(
    ApiConfigStorage config, {
    required Dio dio,
    ApiEndpointPolicy? policy,
    RequestSigner? signer,
  }) : _transport = MetricsApiTransport(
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

  final MetricsApiTransport _transport;
  final DailyMetricsService _dailyMetrics;
  final SleepService _sleep;
  final ActivitiesService _activities;

  Future<List<DayMetric>> fetchDaysBetween({
    required String from,
    required String to,
  }) {
    return _dailyMetrics.fetchRange(from: from, to: to);
  }

  Future<List<HealthSample>> fetchSeriesForDay(String dayKey) async {
    const path = '/api/metrics/series';
    final data = await _transport.getJsonObject(path, query: _dayQuery(dayKey));
    return _parseSeries(path, data);
  }

  Future<List<HeartRateSample>> fetchHeartRateForDay(String dayKey) async {
    const path = '/api/metrics/hr';
    final data = await _transport.getJsonObject(path, query: _dayQuery(dayKey));
    return _parseSamples(path, data, (map, dayKey, at, value) =>
      HeartRateSample(dayKey: dayKey, sampledAt: at, bpm: value.toInt()));
  }

  Future<List<TempSample>> fetchTemperatureForDay(String dayKey) async {
    const path = '/api/metrics/temperature';
    final data = await _transport.getJsonObject(path, query: _dayQuery(dayKey));
    return _parseSamples(path, data, (map, dayKey, at, value) =>
      TempSample(dayKey: dayKey, sampledAt: at, celsius: value.toDouble()));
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

  List<HealthSample> _parseSeries(String path, Map<String, dynamic> data) {
    for (final packet in _list(data, 'days', path)) {
      final metric = (packet as Map)['metric'];
      if (metric is! String || !HealthSeries.values.any((series) => series.name == metric)) {
        throw ApiException.malformed(
          path: path,
          cause: FormatException('Unknown series metric: $metric'),
        );
      }
    }
    return _parseSamples(path, data, (map, dayKey, at, value) =>
      HealthSample(
        metric: HealthSeries.values.byName(map['metric'] as String),
        dayKey: dayKey,
        sampledAt: at,
        value: value.toDouble(),
      ));
  }

  List<T> _parseSamples<T>(
    String path,
    Map<String, dynamic> data,
    T Function(Map<String, dynamic>, String, DateTime, num) create,
  ) {
    final samples = <T>[];
    for (final packet in _list(data, 'days', path)) {
      final map = Map<String, dynamic>.from(packet as Map);
      final dayKey = _requireString(map, 'dayKey', path);
      final startTime = _requireTime(map, 'startTime', path);
      final compact = _compact(map, path);
      for (var i = 0; i < compact.offsets.length; i++) {
        samples.add(create(
          map, dayKey,
          startTime.add(Duration(seconds: compact.offsets[i])),
          compact.values[i],
        ));
      }
    }
    return samples;
  }

  ({List<int> offsets, List<num> values}) _compact(
    Map<String, dynamic> map,
    String path,
  ) {
    final rawOffsets = map['offsets'];
    final rawValues = map['values'];
    if (rawOffsets is! List || rawValues is! List) {
      throw ApiException.malformed(
        path: path,
        cause: const FormatException('Compact sample arrays are missing'),
      );
    }
    if (rawOffsets.length != rawValues.length) {
      throw ApiException.malformed(
        path: path,
        cause: const FormatException('Offset and value counts differ'),
      );
    }
    final offsets = <int>[];
    final values = <num>[];
    for (var i = 0; i < rawOffsets.length; i++) {
      final offset = rawOffsets[i];
      final value = rawValues[i];
      if (offset is! num || value is! num) {
        throw ApiException.malformed(
          path: path,
          cause: const FormatException('Compact sample entry is not numeric'),
        );
      }
      offsets.add(offset.toInt());
      values.add(value);
    }
    return (offsets: offsets, values: values);
  }

  String _requireString(Map<String, dynamic> map, String key, String path) {
    final value = map[key];
    if (value is! String) {
      throw ApiException.malformed(
        path: path,
        cause: FormatException('Expected "$key" to be a string'),
      );
    }
    return value;
  }

  DateTime _requireTime(Map<String, dynamic> map, String key, String path) {
    final raw = _requireString(map, key, path);
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      throw ApiException.malformed(
        path: path,
        cause: FormatException('Expected "$key" to be a timestamp'),
      );
    }
    return parsed.toUtc();
  }

  Map<String, String> _dayQuery(String dayKey) => {
    'from': dayKey,
    'to': dayKey,
  };

  List<dynamic> _list(Map<String, dynamic> data, String key, String path) {
    final value = data[key];
    if (value is List) return List<dynamic>.from(value);
    throw ApiException.malformed(
      path: path,
      cause: FormatException('Expected "$key" to be a JSON list'),
    );
  }
}

final metricsApiClientProvider = Provider<MetricsApiClient>((ref) {
  return MetricsApiClient(
    ref.watch(apiConfigStorageProvider),
    dio: ref.watch(apiDioProvider),
  );
});
