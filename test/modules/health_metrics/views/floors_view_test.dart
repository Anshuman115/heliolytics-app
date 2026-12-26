// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/health_metrics/controllers/floors_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/floors_view.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  FloorsFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const FloorsView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: a day past its goal draws the bars and Ahead', (
      tester,
    ) async {
      await _pump(tester, FloorsFixture.loaded(), mode: mode);

      expect(find.text('FLOORS \u00b7 BY 15:10'), findsOneWidget);
      expect(find.text('\u2039 MON 30 NOV \u203A'), findsOneWidget);
      // The hero number and the 12 o'clock axis label.
      expect(find.text('12'), findsNWidgets(2));
      expect(find.text('floors'), findsOneWidget);
      expect(find.text('Ahead'), findsOneWidget);
      expect(find.byIcon(TdIcons.trendingUp), findsOneWidget);
      expect(find.text('BY THE HOUR'), findsOneWidget);
      expect(find.text('Goal 10'), findsOneWidget);
      expect(find.text('12 of 10'), findsOneWidget);
      expect(find.text('Goal met'), findsOneWidget);
      expect(find.text('Met'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
      expect(find.text('Low'), findsOneWidget);
      expect(find.text('LAST 30 DAYS'), findsOneWidget);
      expect(find.text('30 Nov'), findsOneWidget);
    });

    testWidgets('${mode.name}: a recorded day with no floors is a flat day', (
      tester,
    ) async {
      await _pump(tester, FloorsFixture.flatDay(), mode: mode);

      expect(find.text('0'), findsOneWidget);
      expect(find.text('Ahead'), findsNothing);
      expect(find.text('0 of 10'), findsOneWidget);
      expect(find.text('0% of goal'), findsOneWidget);
      expect(find.text('flat day'), findsOneWidget);
      expect(find.text('FLOORS \u00b7 BY 15:10'), findsOneWidget);
    });

    testWidgets('${mode.name}: no recorded minute draws never counted', (
      tester,
    ) async {
      await _pump(tester, FloorsFixture.neverCounted(), mode: mode);

      expect(find.text('FLOORS'), findsOneWidget);
      expect(find.text('No floors counted'), findsOneWidget);
      expect(find.text('12'), findsNothing);
      expect(find.text('Ahead'), findsNothing);
      expect(find.text('BY THE HOUR'), findsNothing);
      expect(find.text('30 Nov'), findsOneWidget);
    });

    testWidgets('${mode.name}: a pending request draws the skeletons', (
      tester,
    ) async {
      final fixture = FloorsFixture.loading();
      await _pump(tester, fixture, mode: mode);

      expect(find.text('syncing'), findsOneWidget);
      expect(find.byType(HealthMetricsHeroSkeleton), findsOneWidget);
      expect(find.byType(HealthMetricsChartSkeleton), findsOneWidget);
      expect(find.byType(HealthMetricsDotsSkeleton), findsOneWidget);
      expect(find.text('Ahead'), findsNothing);
    });

    testWidgets('${mode.name}: a failed request draws the notice and retry', (
      tester,
    ) async {
      await _pump(tester, FloorsFixture.failed(), mode: mode);

      expect(find.text('sync error'), findsOneWidget);
      expect(find.text('Floors unavailable'), findsOneWidget);
      expect(find.text('No answer from the cloud'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Nothing to show'), findsOneWidget);
      expect(find.text('Try again in a moment.'), findsOneWidget);
      expect(find.text('cloud is quiet'), findsOneWidget);
    });
  }

  testWidgets('the hourly bars are read as one sentence', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, FloorsFixture.loaded());

    expect(
      find.bySemanticsLabel(
        RegExp(r'^floors by the hour, 00:00 to \d\d:\d\d\. Low 0, high \d+ floors$'),
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('06'), findsNothing);
    semantics.dispose();
  });

  testWidgets('the head names the tile on screen, in the words Trends uses', (
    tester,
  ) async {
    await _pump(tester, FloorsFixture.loaded());

    await tester.tap(find.text('W'));
    await tester.pumpAndSettle();
    expect(find.text('7 days'), findsOneWidget);

    await tester.tap(find.text('M'));
    await tester.pumpAndSettle();
    expect(find.text('30 days'), findsOneWidget);
  });

  test('the strip maps a band and the selected day to its dot shape', () {
    final dots = floorsDayDots(const [
      FloorsDayDot(band: FloorsDayBand.met),
      FloorsDayDot(band: FloorsDayBand.close),
      FloorsDayDot(band: FloorsDayBand.low),
      FloorsDayDot(),
      FloorsDayDot(
        dayKey: '2026-11-30',
        band: FloorsDayBand.low,
        isToday: true,
      ),
    ]);

    expect(dots, [
      DotKind.good,
      DotKind.fair,
      DotKind.low,
      DotKind.empty,
      DotKind.today,
    ]);
  });

  testWidgets('the W tile draws the last seven days', (tester) async {
    await _pump(tester, FloorsFixture.loaded());

    await tester.tap(find.text('W'));
    await tester.pumpAndSettle();

    expect(find.text('FLOORS · LAST 7 DAYS'), findsOneWidget);
    expect(find.byType(MetricRangeBarsCard), findsOneWidget);
  });
}
