import 'package:heliolytics/health/data/health_sample.dart';
import 'package:heliolytics/health/data/hr_sample.dart';
import 'package:heliolytics/health/data/day_metric.dart';

List<HealthSample> heartRateAsChartSamples(List<HeartRateSample> samples) => [
  for (final sample in samples)
    heartRateChartSample(
      dayKey: sample.dayKey,
      sampledAt: sample.sampledAt,
      bpm: sample.bpm,
    ),
];

HealthSample heartRateChartSample({
  required String dayKey,
  required DateTime sampledAt,
  required int bpm,
}) => HealthSample(
  metric: 'hr',
  dayKey: dayKey,
  sampledAt: sampledAt,
  value: bpm.toDouble(),
);

({int? bpm, String label, DateTime? at, bool isLive}) resolveHeartRate({
  required DayMetric? day,
  required List<HeartRateSample> samples,
  int? liveBpm,
  DateTime? liveAt,
}) {
  if (liveBpm != null) {
    return (bpm: liveBpm, label: 'LIVE BPM', at: liveAt, isLive: true);
  }
  if (samples.isNotEmpty) {
    final latest = samples.last;
    return (bpm: latest.bpm, label: 'LATEST BPM', at: latest.sampledAt, isLive: false);
  }
  final resting = day?.restingHr?.round();
  return (
    bpm: resting,
    label: resting == null ? 'NO DATA' : 'RESTING BPM',
    at: null,
    isLive: false,
  );
}
