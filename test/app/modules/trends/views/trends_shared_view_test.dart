// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_shared_states.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_shared_fixtures.dart';

void main() {
  setUpAll(() => registerFallbackValue(TrendPeriod.day));
  tearDown(resetGetx);

  testWidgets('a day without a reading draws the no-reading frame', (
    tester,
  ) async {
    final controller = await _pump(tester, SharedScenario.dayNoReading);

    expect(controller.screenState, TrendsScreenState.dayNoReading);
    expect(find.text('HRV · TODAY'), findsOneWidget);
    expect(find.text('no reading'), findsOneWidget);
    expect(find.text('No reading for this day'), findsOneWidget);
    expect(find.text('HRV was not recorded overnight.'), findsOneWidget);
    expect(find.text('nothing overnight'), findsOneWidget);
    expect(find.byIcon(TdIcons.layoutGrid), findsNothing);
  });

  testWidgets('the shared day caption names a past day', (tester) async {
    await _pump(tester, SharedScenario.dayNoReading, dayKey: '2026-11-27');

    expect(find.text('HRV · FRI 27 NOV'), findsOneWidget);
    expect(find.text('HRV · TODAY'), findsNothing);
  });

  testWidgets('a summary without minutes draws the summary-only frame', (
    tester,
  ) async {
    final controller = await _pump(tester, SharedScenario.daySummaryOnly);

    expect(controller.screenState, TrendsScreenState.daySummaryOnly);
    expect(find.text('52'), findsNWidgets(2));
    expect(find.text('ms'), findsOneWidget);
    expect(find.text('good'), findsOneWidget);
    expect(find.text('MINUTE SERIES'), findsOneWidget);
    expect(find.text('Summary only'), findsOneWidget);
    expect(find.text('Minute samples were not recorded.'), findsOneWidget);
    expect(find.text('0 pts'), findsOneWidget);
    expect(find.text('nightly summary'), findsOneWidget);
    expect(find.text('summary is enough'), findsOneWidget);
  });

  testWidgets('a failed minute series keeps the summary', (tester) async {
    final controller = await _pump(tester, SharedScenario.seriesError);

    expect(controller.screenState, TrendsScreenState.seriesError);
    expect(find.text('Minute data failed'), findsOneWidget);
    expect(find.text('Retry, or use the summary.'), findsOneWidget);
    expect(find.text('No minute chart'), findsOneWidget);
    expect(find.text('Summary still available.'), findsOneWidget);
    expect(find.text('summary is safe'), findsOneWidget);
  });

  testWidgets('a day with no metrics draws the nothing-stored frame', (
    tester,
  ) async {
    final controller = await _pump(tester, SharedScenario.noDayData);

    expect(controller.screenState, TrendsScreenState.noDayData);
    expect(find.text('no metrics'), findsOneWidget);
    expect(find.text('Nothing stored'), findsOneWidget);
    expect(find.text('No metrics were saved for this day.'), findsOneWidget);
    expect(find.text('try another day'), findsOneWidget);
  });

  testWidgets('the metric info sheet opens over the day', (tester) async {
    final controller = await _pump(
      tester,
      SharedScenario.infoSheet,
      infoSheet: true,
    );

    expect(controller.screenState, TrendsScreenState.hrvInfoSheet);
    expect(find.text('METRIC INFO'), findsOneWidget);
    expect(
      find.text(
        'Measured during sleep and rest. Compare with yourself, not others.',
      ),
      findsOneWidget,
    );
    expect(find.text('38–48 ms'), findsOneWidget);
    expect(find.text('personal baseline'), findsOneWidget);
    expect(find.text('Got it'), findsOneWidget);
  });

  testWidgets('a failed page load draws the offline banner', (tester) async {
    final controller = await _pump(tester, SharedScenario.pageError);

    expect(controller.screenState, TrendsScreenState.failed);
    expect(find.text('offline'), findsOneWidget);
    expect(find.text("Can't load trends"), findsOneWidget);
    expect(find.text('Backend did not answer'), findsOneWidget);
    expect(find.text('Nothing loaded'), findsOneWidget);
    expect(find.text('Check the strap or the cloud.'), findsOneWidget);
    expect(find.text('nothing to show'), findsOneWidget);
  });

  testWidgets('the page skeleton replaces the switcher and the period', (
    tester,
  ) async {
    final controller = await _pump(tester, SharedScenario.pageLoading);

    expect(controller.screenState, TrendsScreenState.loading);
    expect(find.text('loading'), findsOneWidget);
    expect(find.byType(TrendsMetricSwitcherSkeleton), findsOneWidget);
    expect(find.byType(TrendsPeriodSkeleton), findsOneWidget);
    expect(find.text('HRV'), findsNothing);
  });

  testWidgets('a trend without points draws the empty frame', (tester) async {
    final controller = await _pump(
      tester,
      SharedScenario.trendEmpty,
      period: TrendPeriod.month,
    );

    expect(controller.screenState, TrendsScreenState.trendEmpty);
    expect(find.text('HRV · 30-DAY AVERAGE'), findsOneWidget);
    expect(find.text('no data yet'), findsOneWidget);
    expect(find.text('1 Nov – 30 Nov'), findsOneWidget);
    expect(find.text('No trend data yet'), findsOneWidget);
    expect(find.text('A few more nights will fill this.'), findsOneWidget);
    expect(find.text('learning you'), findsOneWidget);
  });

  testWidgets('a failed trend request draws the trend-error frame', (
    tester,
  ) async {
    final controller = await _pump(
      tester,
      SharedScenario.trendError,
      period: TrendPeriod.month,
    );

    expect(controller.screenState, TrendsScreenState.trendError);
    expect(find.text('offline'), findsOneWidget);
    expect(find.text('Trend unavailable'), findsOneWidget);
    expect(find.text('No answer from the backend'), findsOneWidget);
    expect(find.text('Showing no trend'), findsOneWidget);
    expect(find.text('Try again in a moment.'), findsOneWidget);
    expect(find.text('backend is quiet'), findsOneWidget);
  });

  testWidgets('a loading trend keeps the page and draws skeletons', (
    tester,
  ) async {
    final controller = await _pump(
      tester,
      SharedScenario.trendLoading,
      period: TrendPeriod.month,
    );

    expect(controller.screenState, TrendsScreenState.trendLoading);
    expect(find.text('30 days'), findsOneWidget);
    expect(find.text('HRV'), findsWidgets);
    expect(find.byType(TrendsMetricSwitcherSkeleton), findsNothing);
    expect(find.byType(TrendsPeriodSkeleton), findsNothing);
  });

  testWidgets('an unknown metric draws the whole-page empty frame', (
    tester,
  ) async {
    final controller = await _pump(tester, SharedScenario.unknown);

    expect(controller.screenState, TrendsScreenState.unknownMetric);
    expect(find.text('Unknown metric'), findsOneWidget);
    expect(find.text('This link points nowhere.'), findsOneWidget);
    expect(find.text('metric: skin_temp_v2'), findsOneWidget);
    expect(find.text('Back to Trends'), findsOneWidget);
  });
}

Future<TrendsController> _pump(
  WidgetTester tester,
  SharedScenario scenario, {
  TrendPeriod period = TrendPeriod.day,
  bool infoSheet = false,
  String? dayKey,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);

  final controller = sharedControllerSync(
    scenario: scenario,
    period: period,
    infoSheet: infoSheet,
  );
  if (dayKey != null) {
    controller.dayKey.value = dayKey;
    await controller.load();
  }
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: themed(TdMode.light, TdDayState.on, const TrendsView()),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}
