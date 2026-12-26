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

/// The y domain of a line that has to stay inside its plot.
///
/// It covers every sample and the usual band when there is one, padded so the
/// stroke and the latest dot clear the edges, and never narrower than
/// [minSpan], so a flat or near flat line sits mid-plot instead of stretching
/// noise to full height. A fixed [minY] to [maxY] frame is kept while the data
/// fits inside it, and grows on the side an outlier or the band crosses.
(double minY, double maxY) chartLineBounds(
  Iterable<double> values, {
  double? bandLow,
  double? bandHigh,
  double? minY,
  double? maxY,
  double minSpan = 1,
}) {
  var low = double.infinity;
  var high = double.negativeInfinity;
  for (final value in values) {
    if (value < low) low = value;
    if (value > high) high = value;
  }
  if (bandLow != null && bandHigh != null && bandHigh > bandLow) {
    if (bandLow < low) low = bandLow;
    if (bandHigh > high) high = bandHigh;
  }
  if (low > high) return (minY ?? 0, maxY ?? 1);

  var bottom = minY ?? low;
  var top = maxY ?? high;
  final pad =
      ((top > high ? top : high) - (bottom < low ? bottom : low)).clamp(
        minSpan,
        double.infinity,
      ) *
      _padFraction;
  if (low - pad < bottom) bottom = low - pad;
  if (high + pad > top) top = high + pad;
  if (top - bottom < minSpan) {
    final middle = (top + bottom) / 2;
    bottom = middle - minSpan / 2;
    top = middle + minSpan / 2;
  }
  return (bottom, top);
}


/// The inclusive first and last index of each run a chart line may join.
///
/// [x] gives the position of a sample, or null when it has no reading; it is
/// called once per index on each iteration. A null ends a run and belongs to
/// none. A step back, or one wider than [maxStep], starts a new run, so a gap
/// stays blank. A run of one has equal indices and is drawn as a dot.
Iterable<(int, int)> chartRuns(
  int count, {
  required double? Function(int index) x,
  required double maxStep,
}) sync* {
  var first = 0;
  double? previous;
  for (var index = 0; index < count; index++) {
    final current = x(index);
    if (previous != null &&
        (current == null ||
            current < previous ||
            current - previous > maxStep)) {
      yield (first, index - 1);
      previous = null;
    }
    if (previous == null) first = index;
    previous = current;
  }
  if (previous != null) yield (first, count - 1);
}
