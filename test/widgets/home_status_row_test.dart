import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/health/data/metric_trend_provider.dart';
import 'package:heliolytics/health/home/home_status_row.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';

void main() {
  for (final scenario in [
    (
      name: 'unassessed readings do not count against healthy readings',
      day: const DayMetric(
        dayKey: '2026-08-01',
        hrvRmssd: 35.2,
        spo2Avg: 98,
        spo2Samples: 1,
      ),
      definitions: [MetricCatalog.hrv, MetricCatalog.spo2],
      label: 'ALL CLEAR',
      detail: '1 / 1 in range',
      color: HelioColors.optimalGreen,
    ),
    (
      name: 'assessed out-of-range readings still show a warning',
      day: const DayMetric(
        dayKey: '2026-08-01',
        hrvRmssd: 35.2,
        spo2Avg: 92,
        spo2Samples: 1,
      ),
      definitions: [MetricCatalog.hrv, MetricCatalog.spo2],
      label: 'CHECK METRICS',
      detail: '0 / 1 in range',
      color: HelioColors.recoveryMid,
    ),
    (
      name: 'a building baseline shows a muted neutral state',
      day: const DayMetric(dayKey: '2026-08-01', hrvRmssd: 35.2),
      definitions: [MetricCatalog.hrv],
      label: 'NO DATA',
      detail: 'No assessed vitals yet',
      color: HelioColors.textMuted,
    ),
    (
      name: 'a metric without an assessment does not throw',
      day: const DayMetric(dayKey: '2026-08-01', workoutCalories: 250),
      definitions: [MetricCatalog.calories],
      label: 'NO DATA',
      detail: 'No assessed vitals yet',
      color: HelioColors.textMuted,
    ),
    (
      name: 'missing readings show a muted neutral state',
      day: const DayMetric(dayKey: '2026-08-01'),
      definitions: [MetricCatalog.hrv, MetricCatalog.spo2],
      label: 'NO DATA',
      detail: 'No assessed vitals yet',
      color: HelioColors.textMuted,
    ),
  ]) {
    testWidgets(scenario.name, (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            metricComparisonProvider.overrideWith((ref, dayKey) async => []),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: HomeStatusRow(
                day: scenario.day,
                definitions: scenario.definitions,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final health = find.widgetWithText(HelioSurfaceCard, 'HEALTH');
      final label = find.descendant(
        of: health,
        matching: find.text(scenario.label),
      );
      expect(label, findsOneWidget);
      expect(tester.widget<Text>(label).style?.color, scenario.color);
      expect(
        find.descendant(of: health, matching: find.text(scenario.detail)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: health, matching: find.byIcon(Icons.priority_high)),
        scenario.label == 'CHECK METRICS' ? findsOneWidget : findsNothing,
      );
    });
  }
}
