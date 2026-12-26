// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trends_view.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_metric_fixtures.dart';

void main() {
  setUpAll(() => registerFallbackValue(TrendPeriod.day));
  tearDown(resetGetx);

  testWidgets('HRV Day draws the average, spread and minute line', (
    tester,
  ) async {
    await _pump(tester, TrendsMetric.hrv, TrendPeriod.day);

    expect(find.text('TODAY · AVERAGE'), findsOneWidget);
    expect(find.text('52'), findsWidgets);
    expect(find.text('ms'), findsOneWidget);
    expect(find.text('AVG'), findsOneWidget);
    expect(find.text('MIN'), findsOneWidget);
    expect(find.text('MAX'), findsOneWidget);
    expect(find.text('PTS'), findsOneWidget);
    expect(find.text('38'), findsOneWidget);
    expect(find.text('61'), findsOneWidget);
    expect(find.text('812'), findsOneWidget);
    expect(find.text('Per minute · gaps stay unmeasured'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
  });

  testWidgets('a past HRV Day captions the day instead of TODAY', (
    tester,
  ) async {
    await _pump(
      tester,
      TrendsMetric.hrv,
      TrendPeriod.day,
      dayKey: '2026-11-27',
    );

    expect(find.text('FRI 27 NOV · AVERAGE'), findsOneWidget);
    expect(find.text('TODAY · AVERAGE'), findsNothing);
  });

  testWidgets('HRV No minutes shows the summary-only card', (tester) async {
    await _pump(tester, TrendsMetric.hrv, TrendPeriod.day, noMinutes: true);

    expect(find.text('HRV · TODAY'), findsOneWidget);
    expect(find.text('MINUTE SERIES'), findsOneWidget);
    expect(find.text('Summary only'), findsOneWidget);
    expect(find.text('Minute samples were not recorded.'), findsOneWidget);
    expect(find.text('0 pts'), findsOneWidget);
    expect(find.text('nightly summary'), findsOneWidget);
    expect(find.text('summary is enough'), findsOneWidget);
    expect(find.byType(LineChart), findsNothing);
  });

  testWidgets('HRV Info sheet draws the scrim and the sheet', (tester) async {
    await _pump(tester, TrendsMetric.hrv, TrendPeriod.day, infoSheet: true);

    expect(find.text('HRV'), findsWidgets);
    expect(find.text('METRIC INFO'), findsOneWidget);
    expect(
      find.text(
        'Measured during sleep and rest. Compare with yourself, not others.',
      ),
      findsOneWidget,
    );
    expect(find.text('personal baseline'), findsOneWidget);
    expect(find.text('38–48 ms'), findsOneWidget);
    expect(find.text('Got it'), findsOneWidget);
  });

  testWidgets('HRV W shows the week average, today and stats', (tester) async {
    await _pump(tester, TrendsMetric.hrv, TrendPeriod.week);

    expect(find.text('AVERAGE · 7 DAYS'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('52'), findsOneWidget);
    expect(find.text('47.4'), findsOneWidget);
    expect(find.text('24 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('DAYS'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('37'), findsOneWidget);
    expect(find.text('55'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
  });

  testWidgets('HRV M shows the month average and stats', (tester) async {
    await _pump(tester, TrendsMetric.hrv, TrendPeriod.month);

    expect(find.text('AVERAGE · 30 DAYS'), findsOneWidget);
    expect(find.text('47.0'), findsOneWidget);
    expect(find.text('1 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.text('58'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
  });

  testWidgets('HRV 6M shows the six-month average and stats', (tester) async {
    await _pump(tester, TrendsMetric.hrv, TrendPeriod.sixMonths);

    expect(find.text('AVERAGE · 6 MONTHS'), findsOneWidget);
    expect(find.text('46.4'), findsOneWidget);
    expect(find.text('4 Jun'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('180'), findsOneWidget);
    expect(find.text('35'), findsOneWidget);
    expect(find.text('61'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
  });

  testWidgets('RHR Day draws the hero, baseline card and caption', (
    tester,
  ) async {
    await _pump(tester, TrendsMetric.rhr, TrendPeriod.day);

    expect(find.text('TODAY · RESTING'), findsOneWidget);
    expect(find.text('54'), findsWidgets);
    expect(find.text('bpm'), findsOneWidget);
    expect(find.text('30-DAY BASELINE'), findsOneWidget);
    expect(find.text('56.2 bpm'), findsOneWidget);
    expect(find.text('Today 54'), findsOneWidget);
    expect(find.text('−2.2 ↓'), findsOneWidget);
    expect(find.text('40'), findsOneWidget);
    expect(find.text('70'), findsOneWidget);
    expect(find.text('Recorded once per night'), findsOneWidget);
  });

  testWidgets('RHR W shows the week average and stats', (tester) async {
    await _pump(tester, TrendsMetric.rhr, TrendPeriod.week);

    expect(find.text('AVERAGE · 7 DAYS'), findsOneWidget);
    expect(find.text('56.4'), findsOneWidget);
    expect(find.text('24 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('DAYS'), findsOneWidget);
    expect(find.text('52'), findsOneWidget);
    expect(find.text('61'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
  });

  testWidgets('RHR M shows the month average and stats', (tester) async {
    await _pump(tester, TrendsMetric.rhr, TrendPeriod.month);

    expect(find.text('AVERAGE · 30 DAYS'), findsOneWidget);
    expect(find.text('56.2'), findsOneWidget);
    expect(find.text('1 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
  });

  testWidgets('RHR 6M shows the six-month average and stats', (tester) async {
    await _pump(tester, TrendsMetric.rhr, TrendPeriod.sixMonths);

    expect(find.text('AVERAGE · 6 MONTHS'), findsOneWidget);
    expect(find.text('56.6'), findsOneWidget);
    expect(find.text('4 Jun'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('180'), findsOneWidget);
    expect(find.text('50'), findsOneWidget);
    expect(find.text('62'), findsOneWidget);
  });

  testWidgets('Heart rate Day draws the latest, summary and minute line', (
    tester,
  ) async {
    await _pump(tester, TrendsMetric.heartRate, TrendPeriod.day);

    expect(find.text('TODAY · LATEST 14:32'), findsOneWidget);
    expect(find.text('68'), findsWidgets);
    expect(find.text('bpm'), findsOneWidget);
    expect(find.text('AVG'), findsOneWidget);
    expect(find.text('MIN'), findsOneWidget);
    expect(find.text('MAX'), findsOneWidget);
    expect(find.text('PTS'), findsOneWidget);
    expect(find.text('54'), findsOneWidget);
    expect(find.text('142'), findsOneWidget);
    expect(find.text('1,024'), findsOneWidget);
    expect(find.text('One value per measured minute'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
  });

  testWidgets('Heart rate ranges draw the Day-only card', (tester) async {
    await _pump(tester, TrendsMetric.heartRate, TrendPeriod.week);

    expect(find.text('Day only'), findsOneWidget);
    expect(
      find.text(
        'Heart rate is minute-only. No weekly, monthly or six-month trend.',
      ),
      findsOneWidget,
    );
    expect(find.text('TODAY · LATEST 14:32'), findsOneWidget);
    expect(find.byType(LineChart), findsNothing);
  });

  testWidgets('SpO2 Day shades the normal range and shows the spread', (
    tester,
  ) async {
    await _pump(tester, TrendsMetric.spo2, TrendPeriod.day);

    expect(find.text('TODAY · AVERAGE'), findsOneWidget);
    expect(find.text('97'), findsWidgets);
    expect(find.text('97.0'), findsOneWidget);
    expect(find.text('94'), findsOneWidget);
    expect(find.text('99'), findsOneWidget);
    expect(find.text('356'), findsOneWidget);
    expect(find.text('Normal range shaded · 95–100%'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
  });

  testWidgets('SpO2 W shows the week average and stats', (tester) async {
    await _pump(tester, TrendsMetric.spo2, TrendPeriod.week);

    expect(find.text('AVERAGE · 7 DAYS'), findsOneWidget);
    expect(find.text('96.6'), findsOneWidget);
    expect(find.text('24 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('DAYS'), findsOneWidget);
    expect(find.text('Normal range shaded · 95–100%'), findsNothing);
  });

  testWidgets('SpO2 M shows the month average and stats', (tester) async {
    await _pump(tester, TrendsMetric.spo2, TrendPeriod.month);

    expect(find.text('AVERAGE · 30 DAYS'), findsOneWidget);
    expect(find.text('96.4'), findsOneWidget);
    expect(find.text('1 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
  });

  testWidgets('SpO2 6M shows the six-month average and stats', (tester) async {
    await _pump(tester, TrendsMetric.spo2, TrendPeriod.sixMonths);

    expect(find.text('AVERAGE · 6 MONTHS'), findsOneWidget);
    expect(find.text('96.2'), findsOneWidget);
    expect(find.text('4 Jun'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('180'), findsOneWidget);
  });

  testWidgets('Breath Day shows the rate, spread and shaded normal range', (
    tester,
  ) async {
    await _pump(tester, TrendsMetric.breath, TrendPeriod.day);

    expect(find.text('TODAY · AVERAGE'), findsOneWidget);
    expect(find.text('14.2'), findsWidgets);
    expect(find.text('12.8'), findsOneWidget);
    expect(find.text('16.4'), findsOneWidget);
    expect(find.text('402'), findsOneWidget);
    expect(find.text('rpm'), findsOneWidget);
    expect(find.text('Normal range shaded · 12–16'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
  });

  testWidgets('Breath W shows the week average and stats', (tester) async {
    await _pump(tester, TrendsMetric.breath, TrendPeriod.week);

    expect(find.text('AVERAGE · 7 DAYS'), findsOneWidget);
    expect(find.text('14.6'), findsOneWidget);
    expect(find.text('14.2'), findsOneWidget);
    expect(find.text('24 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('DAYS'), findsOneWidget);
    expect(find.text('13.9'), findsOneWidget);
    expect(find.text('16.1'), findsOneWidget);
    expect(find.text('Normal range shaded · 12–16'), findsNothing);
  });

  testWidgets('Breath M shows the month average and stats', (tester) async {
    await _pump(tester, TrendsMetric.breath, TrendPeriod.month);

    expect(find.text('AVERAGE · 30 DAYS'), findsOneWidget);
    expect(find.text('14.7'), findsOneWidget);
    expect(find.text('1 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.text('13.8'), findsOneWidget);
    expect(find.text('16.1'), findsOneWidget);
  });

  testWidgets('Breath 6M shows the six-month average and stats', (
    tester,
  ) async {
    await _pump(tester, TrendsMetric.breath, TrendPeriod.sixMonths);

    expect(find.text('AVERAGE · 6 MONTHS'), findsOneWidget);
    expect(find.text('14.8'), findsOneWidget);
    expect(find.text('4 Jun'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('180'), findsOneWidget);
    expect(find.text('12.8'), findsOneWidget);
    expect(find.text('16.4'), findsOneWidget);
  });

  testWidgets('SDNN RMSSD selected shows the pills and the RMSSD stats', (
    tester,
  ) async {
    await _pump(tester, TrendsMetric.hrv, TrendPeriod.month, measures: true);

    expect(find.text('RMSSD'), findsOneWidget);
    expect(find.text('SDNN'), findsOneWidget);
    expect(find.text('AVERAGE · 30 DAYS'), findsOneWidget);
    expect(find.text('47.0'), findsOneWidget);
    expect(find.text('52'), findsOneWidget);
    expect(find.text('DAYS'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.text('MIN'), findsOneWidget);
    expect(find.text('37'), findsOneWidget);
    expect(find.text('MAX'), findsOneWidget);
    expect(find.text('58'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
  });

  testWidgets('SDNN selected shows the served summary and usual band', (
    tester,
  ) async {
    await _pump(
      tester,
      TrendsMetric.hrv,
      TrendPeriod.month,
      measures: true,
      hrvMeasure: HrvMeasure.sdnn,
    );

    expect(find.text('AVERAGE · 30 DAYS'), findsOneWidget);
    expect(find.text('39.7'), findsOneWidget);
    expect(find.text('41'), findsOneWidget);
    expect(find.text('DAYS'), findsOneWidget);
    expect(find.text('USUAL LOW'), findsOneWidget);
    expect(find.text('USUAL HIGH'), findsOneWidget);
    expect(find.text('32'), findsOneWidget);
    expect(find.text('46'), findsOneWidget);
    expect(find.text('Usual band · 32–46 ms'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
  });

  testWidgets('SDNN without data draws the placeholder', (tester) async {
    await _pump(
      tester,
      TrendsMetric.hrv,
      TrendPeriod.month,
      measures: true,
      hrvMeasure: HrvMeasure.sdnn,
      sdnnNoData: true,
    );

    expect(find.text('SDNN · 30-DAY AVERAGE'), findsOneWidget);
    expect(find.text('no data yet'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('No SDNN yet'), findsOneWidget);
    expect(find.text('A few nights will fill this.'), findsOneWidget);
    expect(find.byType(LineChart), findsNothing);
  });

  testWidgets('SDNN W keeps the 7-day summary and band', (tester) async {
    await _pump(
      tester,
      TrendsMetric.hrv,
      TrendPeriod.week,
      measures: true,
      hrvMeasure: HrvMeasure.sdnn,
    );

    expect(find.text('AVERAGE · 7 DAYS'), findsOneWidget);
    expect(find.text('39.9'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('Usual band · 32–46 ms'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
  });
}

Future<void> _pump(
  WidgetTester tester,
  TrendsMetric metric,
  TrendPeriod period, {
  bool measures = false,
  HrvMeasure hrvMeasure = HrvMeasure.rmssd,
  bool noMinutes = false,
  bool sdnnNoData = false,
  bool infoSheet = false,
  String? dayKey,
  TdMode mode = TdMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);

  final controller = await metricController(
    metric: metric,
    period: period,
    measures: measures,
    hrvMeasure: hrvMeasure,
    hrvNoMinutes: noMinutes,
    sdnnNoData: sdnnNoData,
    infoSheet: infoSheet,
  );
  if (dayKey != null) {
    controller.dayKey.value = dayKey;
    await controller.load();
  }
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: themed(mode, TdDayState.on, const TrendsView()),
    ),
  );
  await tester.pumpAndSettle();
}
