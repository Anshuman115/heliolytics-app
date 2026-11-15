import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:heliolytics/health/data/health_sample.dart';
import 'package:heliolytics/ui/formatters.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';

LineTooltipItem metricChartTooltip(
  List<HealthSample> samples,
  double startMinute,
  LineBarSpot touched,
  MetricDef definition,
) {
  final sample = samples.reduce((a, b) {
    final ax = a.sampledAt.millisecondsSinceEpoch / 60000 - startMinute;
    final bx = b.sampledAt.millisecondsSinceEpoch / 60000 - startMinute;
    return (ax - touched.x).abs() <= (bx - touched.x).abs() ? a : b;
  });
  final value = definition.formatValue(sample.value, style: MetricValueStyle.tooltip);
  return LineTooltipItem(
    '${formatChartTime(sample.sampledAt)}\n$value',
    const TextStyle(color: Colors.white, fontSize: 11),
  );
}
