import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';

/// The words the Trends frames put around their numbers.
abstract final class TrendsCopy {
  static const String previousDay = 'Previous day';
  static const String nextDay = 'Next day';
  static const String previousMetric = 'Previous metric';
  static const String nextMetric = 'Next metric';
  static const String previousPeriod = 'Previous period';
  static const String nextPeriod = 'Next period';
  static const String close = 'Close';

  /// Use the same precision as the displayed delta; suppress missing values.
  static String? monthComparison(double? delta, {required int decimals}) {
    if (delta == null) return null;
    final shown = double.parse(delta.toStringAsFixed(decimals));
    if (shown < 0) return 'below your month';
    if (shown > 0) return 'above your month';
    return 'steady this month';
  }

  // The Recovery day footnote.
  static const String noStrapScore = 'No score from your strap this night';

  static String nightsScored(int nights) => '$nights nights scored';

  /// The words for one server readiness flag code, or null for a code the app
  /// does not know so it is dropped instead of shown raw.
  static String? readinessFlagText(String code) {
    if (code == 'temp_high') return 'temperature high';
    if (code == 'temp_low') return 'temperature low';
    if (code == 'load_spike') return 'load spike';
    if (code == 'low_coverage') return 'low wear coverage';
    const missing = 'missing:';
    if (code.startsWith(missing)) {
      return 'no ${_readinessFlagLabel(code.substring(missing.length))} data';
    }
    const stale = 'baseline_stale:';
    if (code.startsWith(stale)) {
      return '${_readinessFlagLabel(code.substring(stale.length))} baseline old';
    }
    return null;
  }

  static String _readinessFlagLabel(String name) => switch (name) {
    'hrv' => 'HRV',
    'rhr' => 'resting HR',
    'resp' => 'breath',
    'sleep' => 'sleep',
    'load' => 'load',
    'temp' => 'temperature',
    _ => name,
  };

  // The year frame.

  static const String yearCaption = 'AVERAGE · 12 MONTHS';

  /// The year frame's caption when some weeks have no value.
  static String yearSparseCaption(int weeks, int total) =>
      'AVERAGE · $weeks OF $total WEEKS';

  static String yearRange(String low, String high) =>
      'Weekly averages ran $low to $high.';

  /// The year frame's caption for [metric]. Recovery keeps the bare caption;
  /// every other metric leads with its own label.
  static String yearCaptionFor(TrendsMetric metric) =>
      _yearPrefixed(metric, yearCaption);

  static String yearSparseCaptionFor(
    TrendsMetric metric,
    int weeks,
    int total,
  ) => _yearPrefixed(metric, yearSparseCaption(weeks, total));

  static String _yearPrefixed(TrendsMetric metric, String caption) =>
      switch (metric) {
        TrendsMetric.sleep => 'SLEEP · $caption',
        TrendsMetric.stress => 'STRESS · $caption',
        TrendsMetric.hrv => 'HRV · $caption',
        TrendsMetric.rhr => 'RHR · $caption',
        _ => caption,
      };

  /// The unit the year hero draws after the average.
  static String yearUnit(TrendsMetric metric) => switch (metric) {
    TrendsMetric.hrv => 'ms',
    TrendsMetric.rhr => 'bpm',
    TrendsMetric.stress => '',
    _ => '%',
  };

  static const String goodWeeks = 'Good weeks';
  static const String fair = 'Fair';
  static const String low = 'Low';

  // The Recovery year failed frame.

  static const String failedTitle = "Couldn't load";
  static const String failedSubtitle = 'The last 12 months';
  static const String nothingToShow = 'Nothing to show.';
  static const String checkConnection = 'check your connection';
  static const String retry = 'Retry';

  // The Recovery year saved copy frame.

  static const String offlineTitle = "You're offline";
  static const String savedCopy = 'saved copy';

  static String offlineSubtitle(String? time) =>
      time == null ? 'Saved copy' : 'Saved copy · $time';

  // The shared Trends page chrome.

  static const String pageTitle = 'Trends';
  static const String loadingStatus = 'loading';
  static const String offlineStatus = 'offline';
  static const String thirtyDaysStatus = '30 days';

  // The shared day states.

  static const String pillGood = 'good';
  static const String pillNormal = 'normal';
  static const String pillLow = 'low';
  static const String pillHigh = 'high';
  static const String noReadingPill = 'no reading';
  static const String noMetricsPill = 'no metrics';
  static const String noTrendPill = 'no data yet';

  /// The date the shared frames draw for a day, like MON 30 NOV.
  static String dayStamp(String dayKey) =>
      DateFormat('EEE d MMM').format(dayKeyToDate(dayKey)).toUpperCase();

  /// The day name a Day caption starts with: TODAY on the current IST day,
  /// else the day the frame ends on, like MON 30 NOV.
  static String dayName(TrendsController controller) =>
      controller.isToday ? 'TODAY' : dayStamp(controller.dayKey.value);

  /// The night a Day frame shows: last night on the current IST day, else the
  /// night of the day it is on.
  static String nightName(TrendsController controller) =>
      controller.isToday ? 'Last night' : 'That night';

  static String dayCaption(String label, TrendsController controller) =>
      '$label · ${dayName(controller)}';

  static String points(int count) => '$count pts';

  static const String dayStart = '00:00';
  static const String dayEnd = '23:59';

  static String trendCaption(
    String label,
    TrendPeriod period,
    TrendsController controller,
  ) => switch (period) {
    TrendPeriod.day => dayCaption(label, controller),
    TrendPeriod.week => '$label · 7-DAY AVERAGE',
    TrendPeriod.month => '$label · 30-DAY AVERAGE',
    TrendPeriod.sixMonths || TrendPeriod.year => '$label · 6-MONTH AVERAGE',
  };

  static const String noReadingTitle = 'No reading for this day';

  static String noReadingSubtitle(String label) =>
      '$label was not recorded overnight.';

  static const String noReadingNote = 'nothing overnight';

  static const String noDayTitle = 'Nothing stored';
  static const String noDaySubtitle = 'No metrics were saved for this day.';
  static const String noDayNote = 'try another day';

  static const String minuteSeries = 'MINUTE SERIES';
  static const String avg = 'Avg';
  static const String min = 'Min';
  static const String max = 'Max';
  static const String summaryOnlyTitle = 'Summary only';
  static const String summaryOnlySubtitle = 'Minute samples were not recorded.';
  static const String nightlySummary = 'nightly summary';
  static const String summaryOnlyNote = 'summary is enough';

  static const String seriesFailedTitle = 'Minute data failed';
  static const String seriesFailedSubtitle = 'Retry, or use the summary.';
  static const String noMinuteTitle = 'No minute chart';
  static const String noMinuteSubtitle = 'Summary still available.';
  static const String seriesFailedNote = 'summary is safe';

  // The shared trend states.

  static const String trendEmptyTitle = 'No trend data yet';
  static const String trendEmptySubtitle = 'A few more nights will fill this.';
  static const String trendEmptyNote = 'learning you';

  static const String trendErrorTitle = 'Trend unavailable';
  static const String trendErrorSubtitle = 'No answer from the backend';
  static const String trendErrorCardTitle = 'Showing no trend';
  static const String trendErrorCardSubtitle = 'Try again in a moment.';
  static const String trendErrorNote = 'backend is quiet';

  // The shared page states.

  static const String pageErrorTitle = "Can't load trends";
  static const String pageErrorSubtitle = 'Backend did not answer';
  static const String pageErrorCardTitle = 'Nothing loaded';
  static const String pageErrorCardSubtitle = 'Check the strap or the cloud.';
  static const String pageErrorNote = 'nothing to show';

  // The metric info sheet.

  static const String metricInfoCaption = 'METRIC INFO';
  static const String metricInfoBody =
      'Measured during sleep and rest. Compare with yourself, not others.';
  static const String personalBaseline = 'personal baseline';
  static const String gotIt = 'Got it';

  // The unknown metric page.

  static const String unknownTitle = 'Unknown metric';
  static const String unknownName = 'unknown';
  static const String unknownBody = 'This link points nowhere.';
  static const String unknownBack = 'Back to Trends';

  static String unknownPill(String metric) => 'metric: $metric';

  // The day card value and unit for each metric.

  static String metricLabel(TrendsMetric metric) => switch (metric) {
    TrendsMetric.recovery => 'Recovery',
    TrendsMetric.sleep => 'Sleep',
    TrendsMetric.stress => 'Stress',
    TrendsMetric.hrv => 'HRV',
    TrendsMetric.rhr => 'RHR',
    TrendsMetric.heartRate => 'Heart rate',
    TrendsMetric.spo2 => 'SpO2',
    TrendsMetric.breath => 'Breath',
    TrendsMetric.temp => 'Temp',
    TrendsMetric.load => 'Load',
    TrendsMetric.calories => 'Calories',
    TrendsMetric.avgHr => 'Avg HR',
    TrendsMetric.efficiency => 'Efficiency',
    TrendsMetric.sleepHrs => 'Sleep hrs',
    TrendsMetric.inBed => 'In bed',
  };

  static String metricUnit(TrendsMetric metric) => switch (metric) {
    TrendsMetric.recovery ||
    TrendsMetric.spo2 ||
    TrendsMetric.efficiency => '%',
    TrendsMetric.hrv => 'ms',
    TrendsMetric.rhr || TrendsMetric.heartRate || TrendsMetric.avgHr => 'bpm',
    TrendsMetric.breath => 'br/min',
    TrendsMetric.temp => '°C',
    TrendsMetric.calories => 'kcal',
    TrendsMetric.sleepHrs || TrendsMetric.inBed => 'h',
    TrendsMetric.sleep || TrendsMetric.stress || TrendsMetric.load => '',
  };
}
