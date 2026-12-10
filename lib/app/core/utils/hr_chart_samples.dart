import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';

List<({DateTime sampledAt, double value})> heartRateChartPoints(
  List<HeartRateSample> samples,
) => [
  for (final sample in samples)
    (sampledAt: sample.sampledAt, value: sample.bpm.toDouble()),
];

({int? bpm, String label, DateTime? at, bool isLive}) resolveHeartRate({
  required DayMetric? day,
  required List<HeartRateSample> samples,
  int? liveBpm,
  DateTime? liveAt,
}) {
  if (liveBpm != null) {
    return (bpm: liveBpm, label: 'LIVE', at: liveAt, isLive: true);
  }
  if (samples.isNotEmpty) {
    final latest = samples.last;
    return (bpm: latest.bpm, label: 'LATEST', at: latest.sampledAt, isLive: false);
  }
  final resting = day?.restingHr?.round();
  return (
    bpm: resting,
    label: resting == null ? 'NO DATA' : 'RESTING',
    at: null,
    isLive: false,
  );
}
