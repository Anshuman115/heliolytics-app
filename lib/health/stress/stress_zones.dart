import 'package:heliolytics/health/data/health_sample.dart';
import 'package:heliolytics/health/data/sleep_stage.dart';
import 'package:heliolytics/ui/sample_window.dart';

const double stressMediumMin = 40;

const double stressHighMin = 80;

const double stressGaugeMax = 100;

/// Stress bands. The strap reports 0–100; these are the thresholds we bucket by.
enum StressZone { low, medium, high }

StressZone stressZoneOf(double value) {
  if (value < stressMediumMin) return StressZone.low;
  if (value < stressHighMin) return StressZone.medium;
  return StressZone.high;
}

String stressZoneLabel(StressZone z) => switch (z) {
      StressZone.low => 'LOW',
      StressZone.medium => 'MEDIUM',
      StressZone.high => 'HIGH',
    };

class StressSplit {
  final Map<StressZone, int> minutes;

  const StressSplit(this.minutes);

  int get total =>
      minutes.values.fold(0, (a, b) => a + b);

  int minutesIn(StressZone z) => minutes[z] ?? 0;


  bool get hasData => total > 0;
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

int? highStressShare(List<HealthSample> samples) {
  if (samples.isEmpty) return null;
  final high = samples.where((sample) =>
      stressZoneOf(sample.value) == StressZone.high).length;
  return (high * 100 / samples.length).round();
}

List<HealthSample> stressSamplesInSleep(
  List<HealthSample> samples,
  List<SleepSession> sessions,
) => samples.where((sample) => sessions.any((session) =>
    inSampleWindow(sample.sampledAt, session.startedAt, session.endedAt))).toList();

HealthSample? latestStress(List<HealthSample> samples) {
  if (samples.isEmpty) return null;
  var latest = samples.first;
  for (final s in samples) {
    if (s.sampledAt.isAfter(latest.sampledAt)) latest = s;
  }
  return latest;
}
