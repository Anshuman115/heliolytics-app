import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/widgets/chart_summary.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';

/// Every word and number format on Health metrics › Compare. OpenPencil's frames for
/// `health-metrics/compare` carry the text; the controller carries the numbers
/// and the rules.
abstract final class CompareCopy {
  static const String swap = 'Swap metrics';
  static const String title = 'Compare';

  /// The hero caption over a live count.
  static const String heroCaption = 'DAYS THAT MOVED TOGETHER';

  /// The hero caption over the saved copy, which adds its clock.
  static const String savedHeroLabel = 'MOVED TOGETHER';

  static const String chartCaption = 'OVERLAID';

  /// `LAST 7 DAYS`, the dots card's head over a period of [days] days.
  static String historyCaption(int days) => 'LAST $days DAYS';

  /// The word between the two picker pills.
  static const String versus = 'vs';

  /// `MOVED TOGETHER · 09:40`, the saved copy's hero caption.
  static String savedHeroCaption(String? clock) => clock == null
      ? savedHeroLabel
      : '$savedHeroLabel${HealthMetricsCopy.dot}$clock';

  /// `/30`, the shared days beside the count.
  static String heroUnit(int sharedDays) => '/$sharedDays';

  static String? togetherNote(double? share) => switch (share) {
    null => null,
    >= 0.6 => 'often move together',
    >= 0.3 => 'sometimes together',
    _ => 'rarely together',
  };

  static String? noOverlapNote(String metricA, String metricB) =>
      metricA == 'vo2max' || metricB == 'vo2max' ? 'VO2 needs a workout' : null;

  // The dots card legends.
  static const String legendTogether = 'Together';
  static const String legendMixed = 'Mixed';
  static const String legendApart = 'Apart';
  static const String legendBoth = 'Both';
  static const String legendOneOnly = 'One only';

  // A range with no shared day.
  static const String noOverlap = 'No overlap';
  static const String noDaysWithBoth = 'No days with both';
  static const String tryLongerRange = 'Try a longer range.';
  static const String showSixMonths = 'Show 6M';

  // Notices.
  static const String unavailable = 'Compare unavailable';

  // The picker sheet.
  static const String pickerCaptionPrefix = 'COMPARE ';
  static const String pickerCaptionSuffix = ' WITH';
  static const String pickHeading = 'Pick a metric';
  static const String searchHint = 'Search metrics';
  static const String compareButton = 'Compare';

  /// `COMPARE HRV WITH`, the sheet's caption over its heading.
  static String pickerCaption(String metric) =>
      '$pickerCaptionPrefix${metric.toUpperCase()}$pickerCaptionSuffix';

  /// The metric's name in a picker pill, the picker sheet and the top bar.
  static String metricName(String id) => switch (id) {
    'hrv' => 'HRV',
    'sleepScore' => 'Sleep',
    'restingHr' => 'Resting HR',
    'stressAvg' => 'Stress',
    'steps' => 'Steps',
    'regularity' => 'Regularity',
    'recoveryTime' => 'Recovery time',
    'vo2max' => 'VO2 max',
    _ => id,
  };

  /// The metric's name in the chart legend.
  static String legendName(String id) => switch (id) {
    'sleepScore' => 'Sleep score',
    'recoveryTime' => 'Recovery',
    _ => metricName(id),
  };

  static String unit(String id) => switch (id) {
    'hrv' => 'ms',
    'restingHr' => 'bpm',
    'recoveryTime' => 'h',
    _ => '',
  };

  static String _value(String id, double value) => id == 'steps'
      ? HealthMetricsCopy.stepsCount(value.round())
      : value.round().toString();

  /// `HRV 37–58 ms`: the line's own scale, since each line has one of its own.
  static String legendRange(String id, (double, double)? range) {
    if (range == null) return legendName(id);
    final low = _value(id, range.$1);
    final high = _value(id, range.$2);
    final span = low == high ? low : '$low–$high';
    return '${legendName(id)} ${ChartCopy.withUnit(span, unit(id))}';
  }

  /// What a screen reader says for one line of the chart.
  static String lineSummary(
    String id,
    (double, double)? range, {
    required int missing,
    required int days,
  }) => ChartCopy.summary(
    metric: legendName(id),
    range: range == null
        ? null
        : ChartCopy.range(_value(id, range.$1), _value(id, range.$2), unit(id)),
    gaps: ChartCopy.missing(missing, days),
  );

  static String chartSummary(
    String from,
    String to,
    String first,
    String second,
  ) => '$chartLabel, $from to $to. $first. $second';

  static const String chartLabel = 'Each line on its own scale';

  /// The picker row's icon for a metric id.
  static IconData metricIcon(String id) => switch (id) {
    'sleepScore' => TdIcons.moon,
    'restingHr' => TdIcons.heart,
    'stressAvg' => TdIcons.activity,
    'steps' => TdIcons.footprints,
    'regularity' => TdIcons.repeat,
    'recoveryTime' => TdIcons.timer,
    'hrv' => TdIcons.audioWaveform,
    'vo2max' => TdIcons.wind,
    _ => TdIcons.activity,
  };

  /// `54 bpm`, `11,240`, `32`: the reading a picker row shows beside its name.
  static String pickerValue(String id, num value) => switch (id) {
    'restingHr' => '${value.round()} bpm',
    'steps' => HealthMetricsCopy.stepsCount(value.round()),
    _ => value.round().toString(),
  };

  static final DateFormat _axisFormat = DateFormat('d MMM');

  /// `1 NOV`, the axis label of one day.
  static String axisDay(String dayKey) =>
      _axisFormat.format(dayKeyToDate(dayKey)).toUpperCase();
}
