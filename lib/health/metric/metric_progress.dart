const int metricProgressSleepMax = 100;
const int metricProgressStressMax = 100;
const int metricProgressHrvMax = 120;
const int metricProgressPaiMax = 100;
const int metricProgressRhrMin = 40;
const int metricProgressRhrMax = 100;

enum MetricKind { sleep, stress, hrv, load, pai, restingHr, readiness }

double metricProgress(MetricKind kind, num? value) {
  final v = value ?? 0;
  return switch (kind) {
    MetricKind.sleep => (v / metricProgressSleepMax).clamp(0.0, 1.0),
    MetricKind.stress => (1 - v / metricProgressStressMax).clamp(0.0, 1.0),
    MetricKind.hrv => (v / metricProgressHrvMax).clamp(0.0, 1.0),
    MetricKind.load => (v / metricProgressPaiMax).clamp(0.0, 1.0),
    MetricKind.pai => (v / metricProgressPaiMax).clamp(0.0, 1.0),
    MetricKind.readiness => (v / metricProgressSleepMax).clamp(0.0, 1.0),
    MetricKind.restingHr =>
      (1 -
              (v - metricProgressRhrMin) /
                  (metricProgressRhrMax - metricProgressRhrMin))
          .clamp(0.0, 1.0),
  };
}

/// Guards fl_chart / CircularProgressIndicator from NaN or infinite values.
double safeProgress(double progress) =>
    progress.isFinite ? progress.clamp(0.0, 1.0) : 0.0;
