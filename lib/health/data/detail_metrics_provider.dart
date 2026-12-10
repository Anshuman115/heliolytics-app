import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/health/metrics_api_client.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/temp_sample.dart';

import 'package:heliolytics/app/data/services/health/health_data_revision.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
/// Heavy per-minute datasets (series, continuous HR, temperature) used only by
/// detail/monitor screens. Loads lazily on first watch and is cached for the
/// session; invalidated on sync.
class DetailMetrics {
  final List<HealthSample> series;
  final List<HeartRateSample> heartRate;
  final List<TempSample> temperature;
  const DetailMetrics({
    this.series = const [],
    this.heartRate = const [],
    this.temperature = const [],
  });

  List<HealthSample> seriesFor(String dayKey, HealthSeries metric) =>
      series.where((s) => s.dayKey == dayKey && s.metric == metric).toList();

  List<HeartRateSample> heartRateFor(String dayKey) =>
      heartRate.where((h) => h.dayKey == dayKey).toList()
        ..sort((a, b) => a.sampledAt.compareTo(b.sampledAt));

  List<TempSample> tempFor(String dayKey) =>
      temperature.where((t) => t.dayKey == dayKey).toList();
}

final detailMetricsProvider = FutureProvider.family<DetailMetrics, String>((
  ref,
  dayKey,
) async {
  ref.watch(healthDataRevisionProvider);
  final configured = await ref.watch(apiConfiguredProvider.future);
  if (!configured) throw const ApiNotConfigured();
  final client = ref.read(metricsApiClientProvider);
  final results = await Future.wait<Object>([
    client.fetchSeriesForDay(dayKey),
    client.fetchHeartRateForDay(dayKey),
    client.fetchTemperatureForDay(dayKey),
  ], eagerError: true);
  return DetailMetrics(
    series: results[0] as List<HealthSample>,
    heartRate: results[1] as List<HeartRateSample>,
    temperature: results[2] as List<TempSample>,
  );
});
