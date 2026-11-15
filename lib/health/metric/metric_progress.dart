const int metricProgressSleepMax = 100;
const int metricProgressPaiMax = 100;

enum MetricKind { sleep, load, pai, readiness }

double metricProgress(MetricKind kind, num? value) {
  final v = value ?? 0;
  return switch (kind) {
    MetricKind.sleep => (v / metricProgressSleepMax).clamp(0.0, 1.0),
    MetricKind.load => (v / metricProgressPaiMax).clamp(0.0, 1.0),
    MetricKind.pai => (v / metricProgressPaiMax).clamp(0.0, 1.0),
    MetricKind.readiness => (v / metricProgressSleepMax).clamp(0.0, 1.0),
  };
}

