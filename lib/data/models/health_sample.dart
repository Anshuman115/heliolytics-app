/// The compact series metrics in `GET /api/metrics/series`.
///
/// [skinTemp] carries the skin temperature deviation in degrees Celsius from
/// the night baseline, one reading per minute packet. It feeds the Temp day
/// frame in ticket 045; the absolute temperature stays on
/// `GET /api/metrics/temperature`.
enum HealthSeries { hrv, stress, resp, spo2, sdnn, skinTemp }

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
