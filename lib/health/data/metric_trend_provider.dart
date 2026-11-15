import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/health/data/day_metric.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/health/data/metrics_api_client.dart';
import 'package:heliolytics/health/data/health_data_revision.dart';
import 'package:heliolytics/api/metrics_api_transport.dart';

const int metricTrendWeekDays = 7;
const int metricTrendMonthDays = 30;
const int metricTrendSixMonthsDays = 180;

final metricTrendProvider = FutureProvider.family<List<DayMetric>, int>((
  ref,
  days,
) async {
  ref.watch(healthDataRevisionProvider);
  final configured = await ref.watch(apiConfiguredProvider.future);
  if (!configured) throw const ApiNotConfigured();
  final result = await ref
      .read(metricsApiClientProvider)
      .fetchDays(windowDays: days);
  result.sort((a, b) => a.dayKey.compareTo(b.dayKey));
  return result.length > days ? result.sublist(result.length - days) : result;
});

final metricTrendRangeProvider =
    FutureProvider.family<List<DayMetric>, ({String from, String to})>((
      ref,
      range,
    ) async {
      ref.watch(healthDataRevisionProvider);
      final configured = await ref.watch(apiConfiguredProvider.future);
      if (!configured) throw const ApiNotConfigured();
      final result = await ref
          .read(metricsApiClientProvider)
          .fetchDaysBetween(from: range.from, to: range.to);
      result.sort((a, b) => a.dayKey.compareTo(b.dayKey));
      return result;
    });

final metricComparisonProvider = FutureProvider.family<List<DayMetric>, String>(
  (ref, dayKey) async {
    ref.watch(healthDataRevisionProvider);
    final to = shiftDayKey(dayKey, -1);
    final from = shiftDayKey(to, -29);
    return ref.watch(metricTrendRangeProvider((from: from, to: to)).future);
  },
);
