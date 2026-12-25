import 'package:heliolytics/data/models/health_sample.dart';

const double stressMediumMin = 40;

const double stressHighMin = 80;

/// The strap reports stress on a 0–100 scale.
enum StressZone { low, medium, high }

StressZone stressZoneOf(double value) {
  if (value < stressMediumMin) return StressZone.low;
  if (value < stressHighMin) return StressZone.medium;
  return StressZone.high;
}

class StressSplit {
  final Map<StressZone, int> minutes;

  const StressSplit(this.minutes);

  int get total =>
      minutes.values.fold(0, (a, b) => a + b);

  int minutesIn(StressZone z) => minutes[z] ?? 0;

}

/// Buckets [samples] into bands, one minute per sample.
///
/// The strap emits stress roughly once a minute; a gap means the band was off
/// the wrist, so missing minutes are simply absent rather than interpolated —
/// counting them would inflate whichever band happened to precede the gap.
StressSplit splitStressByZone(List<HealthSample> samples) {
  final out = <StressZone, int>{};
  for (final s in samples) {
    final z = stressZoneOf(s.value);
    out[z] = (out[z] ?? 0) + 1;
  }
  return StressSplit(out);
}

