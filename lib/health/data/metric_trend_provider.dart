import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/health/data/day_metric.dart';
import 'package:heliolytics/sync/cloud_sync_provider.dart';
import 'package:heliolytics/health/data/detail_metrics_provider.dart';
import 'package:heliolytics/core/day_key.dart';

final metricTrendProvider = FutureProvider.family<List<DayMetric>, int>((
  ref,
  days,
) async {
  final configured = await ref.read(apiConfiguredProvider.future);
  if (!configured) return const [];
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
      final configured = await ref.read(apiConfiguredProvider.future);
      if (!configured) return const [];
      final result = await ref
          .read(metricsApiClientProvider)
          .fetchDaysBetween(from: range.from, to: range.to);
      result.sort((a, b) => a.dayKey.compareTo(b.dayKey));
      return result;
    });

final metricComparisonProvider = FutureProvider.family<List<DayMetric>, String>(
  (ref, dayKey) async {
    final to = shiftDayKey(dayKey, -1);
    final from = shiftDayKey(to, -29);
    return ref.watch(metricTrendRangeProvider((from: from, to: to)).future);
  },
);
