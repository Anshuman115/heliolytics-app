/// The compact series metrics in `GET /api/metrics/series`.
enum HealthSeries { hrv, stress, resp, spo2, sdnn }

class HealthSample {
  final HealthSeries metric;
  final String dayKey;
  final DateTime sampledAt;
  final double value;

  const HealthSample({
    required this.metric,
    required this.dayKey,
    required this.sampledAt,
    required this.value,
  });

}
