/// The dot weight of one day on the 30 day strip, shared by the heart points
/// and active minutes rows: met at or above the aim, close from 80 per cent
/// of it, low below.
enum HealthMetricBand { met, close, low }

/// The share of the aim a seven day total needs to read close.
const double healthMetricCloseFraction = 0.8;

/// The dot weight for a rolling seven day total, or null when the server has
/// no total for that day.
HealthMetricBand? healthMetricBand(int? total, int aim) {
  if (total == null || aim <= 0) return null;
  if (total >= aim) return HealthMetricBand.met;
  if (total >= aim * healthMetricCloseFraction) {
    return HealthMetricBand.close;
  }
  return HealthMetricBand.low;
}
