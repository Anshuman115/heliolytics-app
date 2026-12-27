import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/core/widgets/chart_summary.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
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

  static const String vsMonth = 'VS 30-DAY AVERAGE';

  // The plots.

  static const String today = 'TODAY';

  /// The shaded band that is the wearer's own usual range.
  static const String usual = 'Usual';

  /// The shaded band that is a fixed normal range, the same for everyone.
  static const String normal = 'Normal';

  /// Temp's fixed band around the wearer's own baseline.
  static const String inRange = 'In range';

  /// A minute of the day on the chosen clock: `14:32` or `2:32 pm`.
  static String clockAt(double minute) {
    final whole = minute.floor();
    return formatWallClock(DateTime(2000, 1, 1, whole ~/ 60, whole % 60));
  }

  /// `24 Nov`, or `Nov` at the ends of a six-month frame.
  static String axisDate(String dayKey, {bool months = false}) =>
      months
          ? DateFormat('MMM').format(dayKeyToDate(dayKey))
          : formatShortDate(dayKey);

  static String lowHigh(String low, String high, String unit) =>
      'Low $low · High ${ChartCopy.withUnit(high, unit)}';

  /// A plot's shaded band by name: `Usual 38–45 ms`, or
  /// `In range −0.5 to +0.5 °C` where a dash would read as a minus.
  static String band(String name, String low, String high, String unit) {
    final joint = low.startsWith('\u2212') ? ' to ' : '–';
    return '$name ${ChartCopy.withUnit('$low$joint$high', unit)}';
  }

  static String latestAt(String time) => 'Latest $time';

  static const String degrees = '°C';
  static const String degreesFromUsual = '°C from usual';
  static const String skinNotBody =
      'Skin temperature at your wrist, not body temperature. '
      'Touch the line to pick a time.';
  static const String readingBefore = 'Reading before';
  static const String readingAfter = 'Reading after';

  static String pointCount(String count) => '$count pts';

  static String usualBand(String low, String high, String unit) =>
      'Usual band · ${ChartCopy.withUnit('$low–$high', unit)}';

  // Stress.

  static const String latest = 'Latest';
  static const String sleepScore = 'Sleep score';
  static const String stressLow = 'LOW';
  static const String stressMedium = 'MEDIUM';
  static const String stressHigh = 'HIGH';
  static const String duringSleep = 'DURING SLEEP';
  static const String wholeDay = 'WHOLE DAY';
  static const String stressByHour = 'Stress, hourly averages';

  static String stressZone(StressZone zone) => switch (zone) {
    StressZone.low => 'Low',
    StressZone.medium => 'Medium',
    StressZone.high => 'High',
  };

  static String stressAverage(String average, StressZone zone) =>
      'Average $average · ${stressZone(zone)}';

  static String recorded(String duration) => '$duration recorded';

  static String sleepShaded(String start) => '$start · sleep shaded';

  static const String sleepCycle = 'SLEEP CYCLE';

  /// What a screen reader says for the sleep cycle strip.
  static const String sleepCycleChart = 'Sleep cycle';

  static String sleepStage(SleepStageKind kind) => switch (kind) {
    SleepStageKind.light => 'Light',
    SleepStageKind.rem => 'REM',
    SleepStageKind.deep => 'Deep',
    SleepStageKind.awake => 'Awake',
    SleepStageKind.unknown => '',
  };

  static String dayAverage(TrendsController controller) =>
      '${dayName(controller)} · AVERAGE';

  // The Recovery day footnote.
  static const String noStrapScore = 'No score from your strap this night';

  static String nightsScored(int nights) => '$nights nights scored';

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
    TrendsMetric.sleep || TrendsMetric.stress => '',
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
  static const String savedStatus = 'saved';

  /// The span the page head names: the period on screen.
  static String pageSpan(TrendsController controller) => periodStatus(
    controller.period.value.index,
    dayKey: controller.dayKey.value,
    isToday: controller.isToday,
  );

  // The shared day states.

  static const String pillGood = 'good';
  static const String pillInRange = 'in range';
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

  /// The same day in a sentence: Today, or `30 Nov` on an older day.
  static String dayLabel(TrendsController controller) =>
      controller.isToday ? 'Today' : axisDate(controller.dayKey.value);

  /// The night a Day frame shows: last night on the current IST day, else the
  /// night of the day it is on.
  static String nightName(TrendsController controller) =>
      controller.isToday ? 'Last night' : 'That night';

  static String dayCaption(String label, TrendsController controller) =>
      '$label · ${dayName(controller)}';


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
    TrendsMetric.breath => 'rpm',
    TrendsMetric.temp => '°C',
    TrendsMetric.calories => 'kcal',
    TrendsMetric.sleepHrs || TrendsMetric.inBed => 'h',
    TrendsMetric.sleep || TrendsMetric.stress || TrendsMetric.load => '',
  };
}
