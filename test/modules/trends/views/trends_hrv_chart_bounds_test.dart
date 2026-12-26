// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/modules/trends/views/trends_view.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_metric_fixtures.dart';

/// 27 to 90 ms against the fixture's 38 to 48 ms usual band, well past the
/// OpenPencil's fixed 18 to 69 frame on the high side.
const List<double> _wide = [27, 44, 90, 43, 60];

void main() {
  setUpAll(() => registerFallbackValue(TrendPeriod.day));
  tearDown(resetGetx);

  testWidgets('a value past the frame widens it and a lone point has a dot', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          const SizedBox(
            width: 300,
            height: 120,
            child: TrendLineChart(
              points: [
                TrendChartPoint(x: 100, value: 97),
                TrendChartPoint(x: 400, value: 86),
                TrendChartPoint(x: 401, value: 95),
              ],
              minY: 91.5,
              maxY: 100.5,
              minX: 0,
              maxX: trendDayLastMinute,
            ),
          ),
        ),
      ),
    );

    final data = tester.widget<LineChart>(find.byType(LineChart)).data;
    expect(data.minY, lessThan(86));
    expect(data.maxY, 100.5);
    expect((data.minX, data.maxX), (0, 1439));
    expect(data.lineBarsData.first.dotData.show, isTrue);
    expect(data.lineBarsData[1].dotData.show, isFalse);
  });

  testWidgets('the accent marks the last slot only when it is measured', (
    tester,
  ) async {
    Future<List<LineChartBarData>> bars(List<double?> values) async {
      await tester.pumpWidget(
        MaterialApp(
          home: themed(
            TdMode.light,
            TdDayState.on,
            SizedBox(
              width: 300,
              height: 120,
              child: TrendLineChart(
                points: [
                  for (final (index, value) in values.indexed)
                    TrendChartPoint(x: index.toDouble(), value: value),
                ],
              ),
            ),
          ),
        ),
      );
      final data = tester.widget<LineChart>(find.byType(LineChart)).data;
      expect((data.minX, data.maxX), (0, values.length - 1));
      return data.lineBarsData;
    }

    final measured = await bars(const [50, 52, 51]);
    expect(measured, hasLength(2));
    expect(measured.first.spots, const [
      FlSpot(0, 50),
      FlSpot(1, 52),
      FlSpot(2, 51),
    ]);
    expect(measured.last.spots, const [FlSpot(2, 51)]);

    final missing = await bars(const [50, 52, null, 51, null]);
    expect(missing, hasLength(2));
    expect(missing.first.spots, const [FlSpot(0, 50), FlSpot(1, 52)]);
    expect(missing.last.spots, const [FlSpot(3, 51)]);
    expect(missing.last.dotData.show, isTrue);
    expect(missing.last.color, TdColors.lightOn.ink);
  });

  testWidgets('the Day line holds every minute and the band', (tester) async {
    final controller = await metricController(
      metric: TrendsMetric.hrv,
      period: TrendPeriod.day,
    );
    controller.hrvDay.value = MetricDaySummary(
      dayKey: metricDayKey,
      value: 60,
      average: 52,
      min: 27,
      max: 90,
      points: _wide.length,
      chart: [
        for (final (index, value) in _wide.indexed)
          TrendChartPoint(x: 330 + index.toDouble(), value: value),
      ],
    );

    final data = await _chart(tester);

    _expectHolds(data, values: _wide);
  });

  testWidgets('the W line holds an outlier day and the band', (tester) async {
    final controller = await metricController(
      metric: TrendsMetric.hrv,
      period: TrendPeriod.week,
    );
    controller.hrvTrend.value = MetricTrendSummary(
      fromDayKey: '2026-11-24',
      toDayKey: metricDayKey,
      average: 52,
      today: 60,
      min: 27,
      max: 90,
      daysWithData: _wide.length,
      points: [
        for (final value in _wide)
          TrendPoint(
            fromDayKey: '2026-11-24',
            toDayKey: '2026-11-24',
            value: value,
          ),
      ],
    );

    final data = await _chart(tester);

    _expectHolds(data, values: _wide);
  });

  testWidgets('a quiet Day keeps the OpenPencil frame', (tester) async {
    await metricController(metric: TrendsMetric.hrv, period: TrendPeriod.day);

    final data = await _chart(tester);

    expect(data.minY, 18);
    expect(data.maxY, 69);
  });
}

Future<LineChartData> _chart(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: themed(TdMode.light, TdDayState.on, const TrendsView()),
    ),
  );
  await tester.pumpAndSettle();
  return tester.widget<LineChart>(find.byType(LineChart)).data;
}

void _expectHolds(LineChartData data, {required List<double> values}) {
  for (final value in values) {
    expect(value, greaterThan(data.minY));
    expect(value, lessThan(data.maxY));
  }
  for (final band in data.rangeAnnotations.horizontalRangeAnnotations) {
    expect(band.y1, greaterThan(data.minY));
    expect(band.y2, lessThan(data.maxY));
  }
}
