const _padFraction = 0.08;

/// Safe min/max for fl_chart when samples are flat or zero.
(double minY, double maxY) chartYBounds(Iterable<double> values) {
  final vals = values.toList();
  if (vals.isEmpty) return (0, 1);
  var min = vals.reduce((a, b) => a < b ? a : b);
  var max = vals.reduce((a, b) => a > b ? a : b);
  if (min == max) {
    final bump = min == 0 ? 1.0 : min.abs() * _padFraction + 1;
    return (min - bump, max + bump);
  }
  final span = max - min;
  return (min - span * _padFraction, max + span * _padFraction);
}

double chartXInterval(double maxX) {
  if (maxX <= 0) return 1;
  return (maxX / 4).clamp(1.0, double.infinity);
}
