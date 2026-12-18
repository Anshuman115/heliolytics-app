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

double chartXInterval(double maxX) {
  if (maxX <= 0) return 1;
  return (maxX / 4).clamp(1.0, double.infinity);
}
