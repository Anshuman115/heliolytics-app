/// The three dot bands of the Trends rows in ticket 045: Temp, Load,
/// Calories, Sleep hrs and In bed.
///
/// The thresholds are the ticket's design table and are the only place the app
/// decides a band. A value outside a band's range is never drawn as a fourth
/// band.
enum TrendBand { good, fair, low }

/// The Trends rows whose day values fall into three bands.
enum BandedMetric { temp, load, calories, sleepHrs, inBed }

/// The band of one value for [metric].
///
/// A null Load or Calories value means a day with no training or no workout
/// and counts as 0. A null Temp, Sleep hrs or In bed value means the day has no
/// reading and stays null, so the caller can leave the day out of tiles and
/// dots.
TrendBand? trendBand(BandedMetric metric, double? value) {
  final resolved = value ?? (_countsNullAsZero(metric) ? 0 : null);
  if (resolved == null) return null;

  switch (metric) {
    case BandedMetric.temp:
      if (resolved.abs() <= 0.5) return TrendBand.good;
      return resolved > 0 ? TrendBand.fair : TrendBand.low;
    case BandedMetric.load:
      if (resolved >= 14) return TrendBand.good;
      if (resolved >= 7) return TrendBand.fair;
      return TrendBand.low;
    case BandedMetric.calories:
      if (resolved >= 500) return TrendBand.good;
      if (resolved >= 300) return TrendBand.fair;
      return TrendBand.low;
    case BandedMetric.sleepHrs:
    case BandedMetric.inBed:
      if (resolved >= 480) return TrendBand.good;
      if (resolved >= 420) return TrendBand.fair;
      return TrendBand.low;
  }
}

/// The Avg HR day chip in ticket 045.
enum AvgHrChip { normal, high, low }

/// The Efficiency day chip in ticket 045.
enum EfficiencyChip { good, fair, low }

/// The Avg HR day chip.
///
/// Normal when the day average is within 5 bpm of the 30-day mean, high above
/// that and low below it. A missing day value or a missing mean gives no chip.
AvgHrChip? avgHrChip(double? avgHr, double? thirtyDayMean) {
  if (avgHr == null || thirtyDayMean == null) return null;
  final delta = avgHr - thirtyDayMean;
  if (delta.abs() <= 5) return AvgHrChip.normal;
  return delta > 0 ? AvgHrChip.high : AvgHrChip.low;
}

/// The Efficiency day chip.
///
/// Good from 85 percent, fair from 75 to under 85 and low below that. A
/// missing value gives no chip.
EfficiencyChip? efficiencyChip(double? efficiencyPct) {
  if (efficiencyPct == null) return null;
  if (efficiencyPct >= 85) return EfficiencyChip.good;
  if (efficiencyPct >= 75) return EfficiencyChip.fair;
  return EfficiencyChip.low;
}

/// How many values of each band a period holds.
class BandCounts {
  const BandCounts({this.good = 0, this.fair = 0, this.low = 0});

  final int good;
  final int fair;
  final int low;
}

/// Counts the three bands over [values] for [metric].
///
/// A null Temp, Sleep hrs or In bed value is skipped. A null Load or Calories
/// value counts as 0, so it lands in the low band.
BandCounts countBands(BandedMetric metric, Iterable<double?> values) {
  var good = 0;
  var fair = 0;
  var low = 0;
  for (final value in values) {
    switch (trendBand(metric, value)) {
      case TrendBand.good:
        good++;
      case TrendBand.fair:
        fair++;
      case TrendBand.low:
        low++;
      case null:
        break;
    }
  }
  return BandCounts(good: good, fair: fair, low: low);
}

/// The six-month dots of [metric]: 12 buckets of 15 days, oldest first.
///
/// [dailyValues] holds one value per day from the first day of the range, so
/// its first 15 entries are the oldest bucket. A bucket's band comes from the
/// mean of its days: a null Load or Calories day counts as 0, a null Temp,
/// Sleep hrs or In bed day is left out, and a bucket with no reading at all is
/// null.
List<TrendBand?> sixMonthDots(BandedMetric metric, List<double?> dailyValues) =>
    [
      for (var bucket = 0; bucket < 12; bucket++)
        _bucketBand(metric, dailyValues, bucket * 15, 15),
    ];

TrendBand? _bucketBand(
  BandedMetric metric,
  List<double?> values,
  int start,
  int length,
) {
  var sum = 0.0;
  var count = 0;
  for (var index = start; index < start + length; index++) {
    final value = index < values.length ? values[index] : null;
    if (value == null) {
      if (!_countsNullAsZero(metric)) continue;
      count++;
      continue;
    }
    sum += value;
    count++;
  }
  return count == 0 ? null : trendBand(metric, sum / count);
}

bool _countsNullAsZero(BandedMetric metric) =>
    metric == BandedMetric.load || metric == BandedMetric.calories;
