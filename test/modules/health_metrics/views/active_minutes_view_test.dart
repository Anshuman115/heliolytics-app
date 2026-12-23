// ignore_for_file: deprecated_member_use

import 'package:mocktail/mocktail.dart';
import 'package:get/get.dart';
import 'package:heliolytics/modules/health_metrics/controllers/active_minutes_controller.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/health_metrics/views/active_minutes_view.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  ActiveMinutesFixture fixture, {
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
        child: themed(mode, TdDayState.on, const ActiveMinutesView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: the week draws the total and the gap', (
      tester,
    ) async {
      await _pump(tester, ActiveMinutesFixture.weekVs150(), mode: mode);

      expect(find.text('ACTIVE MIN \u00b7 LAST 7 DAYS'), findsOneWidget);
      expect(find.text('118'), findsOneWidget);
      expect(find.text('min'), findsOneWidget);
      expect(find.text('32 to go'), findsOneWidget);
      expect(find.text('BY DAY'), findsOneWidget);
      expect(find.text('Moderate'), findsOneWidget);
      expect(find.text('Vigorous \u00d72'), findsOneWidget);
      expect(find.text('118 of 150'), findsOneWidget);
      expect(find.text('Hard minutes count twice'), findsOneWidget);
      expect(find.text('steady week'), findsOneWidget);
    });

    testWidgets('${mode.name}: a met aim replaces the gap with its day', (
      tester,
    ) async {
      await _pump(tester, ActiveMinutesFixture.aimMet(), mode: mode);

      expect(find.text('164'), findsOneWidget);
      expect(find.text('Aim met'), findsOneWidget);
      expect(find.byIcon(TdIcons.check), findsOneWidget);
      expect(find.text('164 of 150'), findsOneWidget);
      expect(find.text('Met on Sunday'), findsOneWidget);
      expect(find.text('met this week'), findsOneWidget);
    });

    testWidgets('${mode.name}: the day detail draws its hours and figures', (
      tester,
    ) async {
      await _pump(tester, ActiveMinutesFixture.dayDetail(), mode: mode);

      expect(find.text('ACTIVE MIN'), findsOneWidget);
      expect(find.text('\u2039 MON 30 NOV \u203a'), findsOneWidget);
      expect(find.text('32'), findsOneWidget);
      expect(find.text('9 hard'), findsOneWidget);
      expect(find.byIcon(TdIcons.flame), findsOneWidget);
      expect(find.text('BY THE HOUR'), findsOneWidget);
      expect(find.text('Brisk'), findsOneWidget);
      expect(find.text('Hard \u00d72'), findsOneWidget);
      expect(find.text('BRISK'), findsOneWidget);
      expect(find.text('HARD'), findsOneWidget);
      expect(find.text('FROM HR'), findsOneWidget);
      expect(find.text('14 min'), findsOneWidget);
      expect(find.text('9 min'), findsOneWidget);
      expect(find.text('12 min'), findsOneWidget);
      expect(find.text('the run did most'), findsOneWidget);
    });
  }

  testWidgets('the Day and week tiles switch the range', (tester) async {
    await _pump(tester, ActiveMinutesFixture.weekVs150());

    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    expect(find.text('ACTIVE MIN'), findsOneWidget);
    expect(find.text('BY THE HOUR'), findsOneWidget);

    await tester.tap(find.text('W'));
    await tester.pumpAndSettle();
    expect(find.text('ACTIVE MIN \u00b7 LAST 7 DAYS'), findsOneWidget);
    expect(find.text('BY DAY'), findsOneWidget);
  });

  testWidgets('a failed request draws its notice', (tester) async {
    await _pump(tester, ActiveMinutesFixture.failed());

    expect(find.text('Minutes unavailable'), findsOneWidget);
    expect(find.text('No answer from the cloud'), findsOneWidget);
    expect(find.text('sync error'), findsOneWidget);
    expect(find.text('cloud is quiet'), findsOneWidget);
  });

  testWidgets('a saved copy draws the offline notice and its time', (
    tester,
  ) async {
    await _pump(tester, ActiveMinutesFixture.offline());

    expect(find.text("You're offline"), findsOneWidget);
    expect(find.text('Showing the 09:40 sync'), findsOneWidget);
    expect(find.text('last seen 09:40'), findsOneWidget);
    expect(find.text('109'), findsOneWidget);
    expect(find.text('41 to go'), findsOneWidget);
    expect(find.text('BY DAY'), findsNothing);
  });

  testWidgets('a pending request draws the skeletons', (tester) async {
    await _pump(tester, ActiveMinutesFixture.loading());

    expect(find.byType(HealthMetricsHeroSkeleton), findsOneWidget);
    expect(find.byType(HealthMetricsChartSkeleton), findsOneWidget);
    expect(find.text('syncing'), findsOneWidget);
  });

  testWidgets('the day arrows stop at today', (tester) async {
    final fixture = ActiveMinutesFixture.dayDetail();
    await _pump(tester, fixture);
    final controller = Get.find<ActiveMinutesController>();
    controller.dayKey.value = todayDayKey();
    await tester.pumpAndSettle();
    clearInteractions(fixture.metrics);

    final nav = tester.getRect(find.byType(HealthMetricsDateNav));
    await tester.tapAt(Offset(nav.right - 8, nav.center.dy));
    await tester.pumpAndSettle();

    expect(controller.dayKey.value, todayDayKey());
    verifyNever(() => fixture.metrics.fetchActiveMinutes(any()));
  });

  testWidgets('only the Day and W tiles are drawn', (tester) async {
    await _pump(tester, ActiveMinutesFixture.weekVs150());

    for (final tile in ['M', '6M', 'Y']) {
      expect(
        find.descendant(
          of: find.byType(MetricPeriodControl),
          matching: find.text(tile),
        ),
        findsNothing,
      );
    }
  });
}
