import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/health/data/day_metric.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';

void main() {
  const day = DayMetric(
    dayKey: '2026-08-01',
    hrvRmssd: 35.2,
    restingHr: 61.5,
    respRate: 14.3,
    spo2Avg: 98.2,
    spo2Samples: 1,
    readiness: 78,
  );

  for (final scenario in [
    (definition: MetricCatalog.hrv, summary: '35.2', formatted: '35.2 ms'),
    (definition: MetricCatalog.restingHr, summary: '61.5', formatted: '61.5 bpm'),
    (
      definition: MetricCatalog.respiratoryRate,
      summary: '14.3',
      formatted: '14.3 br/min',
    ),
    (definition: MetricCatalog.spo2, summary: '98.2', formatted: '98.2%'),
    (definition: MetricCatalog.readiness, summary: '78%', formatted: '78%'),
  ]) {
    test('${scenario.definition.id} uses summary precision and suffixes', () {
      final definition = scenario.definition;
      expect(definition.summaryValue(day), scenario.summary);
      expect(definition.scalarValue(day), scenario.formatted);
      expect(definition.formatValue(definition.value(day)), scenario.formatted);
    });
  }

  test('explicit styles still override summary formatting', () {
    expect(MetricCatalog.temperature.formatValue(35.24), '35.2 °C');
    expect(
      MetricCatalog.restingHr.formatValue(
        61.5,
        style: MetricValueStyle.statistics,
      ),
      '62',
    );
    expect(
      MetricCatalog.hrv.formatValue(35.2, style: MetricValueStyle.tooltip),
      '35 ms',
    );
  });

  test('missing values stay unavailable', () {
    expect(MetricCatalog.hrv.formatValue(null), '—');
    expect(MetricCatalog.hrv.scalarValue(null), isNull);
  });

  test('dead catalog entries are not routable', () {
    expect(MetricCatalog.byId('pai'), isNull);
    expect(MetricCatalog.byId('steps'), isNull);
  });
}
