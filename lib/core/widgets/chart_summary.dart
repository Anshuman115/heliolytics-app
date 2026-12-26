import 'package:flutter/widgets.dart';

/// What a screen reader says for a chart.
abstract final class ChartCopy {
  static const String noReadings = 'No readings';

  /// `52 ms`, `97%`, or the bare value for a score.
  static String withUnit(String value, String unit) => switch (unit) {
    '' => value,
    '%' => '$value%',
    _ => '$value $unit',
  };

  static String range(String low, String high, String unit) => low == high
      ? withUnit(low, unit)
      : 'Low $low, high ${withUnit(high, unit)}';

  static String latest(String value, String unit, String time) =>
      'Latest ${withUnit(value, unit)} at $time';

  static String? gaps(int count) => switch (count) {
    0 => null,
    1 => '1 gap without readings',
    _ => '$count gaps without readings',
  };

  static String? missing(int count, int total) =>
      count == 0 ? null : '$count of $total without a reading';

  /// One sentence for a whole plot. A null [range] is a plot with no reading.
  static String summary({
    required String metric,
    String? from,
    String? to,
    required String? range,
    String? latest,
    String? gaps,
  }) => [
    if (from != null && to != null) '$metric, $from to $to' else metric,
    range ?? noReadings,
    ?latest,
    ?gaps,
  ].join('. ');
}

/// A plot read out as one sentence; its marks and labels stay silent.
class ChartSummary extends StatelessWidget {
  const ChartSummary({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: label,
    child: ExcludeSemantics(child: child),
  );
}
