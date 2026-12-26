// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/health_sample.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/modules/hrv_detail/controllers/hrv_detail_controller.dart';
import 'package:heliolytics/modules/hrv_detail/views/hrv_detail_chart.dart';
import 'package:heliolytics/modules/hrv_detail/views/hrv_detail_copy.dart';
import 'package:heliolytics/modules/hrv_detail/views/hrv_detail_header.dart';
import 'package:heliolytics/modules/hrv_detail/views/hrv_detail_view.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../support/large_text.dart';
import '../../../support/readable_text.dart';
import '../../../core/support/component_harness.dart';
import '../hrv_detail_test_support.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockShell extends Mock
    with _ServiceLifecycle
    implements ShellNavController {}

Future<HrvDetailController> _pump(
  WidgetTester tester,
  Fixture fixture, {
  String dayKey = todayKey,
  Widget Function()? app,
}) async {
  final controller = fixture.put(dayKey: dayKey);
  Get.put<HrvDetailController>(controller);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 1000);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    app?.call() ??
        MaterialApp(
          home: SizedBox(
            width: 360,
            height: 1000,
            child: themed(TdMode.light, TdDayState.on, const HrvDetailView()),
          ),
        ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUpAll(() async {
    await loadOpenPencilFonts();
    registerFallbackValue(NavTab.today);
    registerFallbackValue(TrendPeriod.day);
  });
  tearDown(resetGetx);

  testWidgets('a served day draws the line and its three tiles', (
    tester,
  ) async {
    await _pump(tester, Fixture());
    expect(find.byType(HrvLineChart), findsOneWidget);
    expect(find.text(HrvDetailCopy.failedTitle), findsNothing);
    expect(find.text('44\u201360'), findsOneWidget);
    expect(find.text('51'), findsOneWidget);
    expect(find.text('+2'), findsOneWidget);
    // Each tile is read as one item.
    expect(find.bySemanticsLabel('7-night avg\n51'), findsOneWidget);
  });

  testWidgets('no word breaks at 2.0 text', (tester) async {
    Get.put<HrvDetailController>(Fixture().put());
    await pumpAtTextScale(tester, const HrvDetailView(), width: 320, scale: 2);
    expect(tester.takeException(), isNull);
    expect(brokenWords(), isEmpty);
  });

  testWidgets('a day with no reading draws the empty night', (tester) async {
    final fixture = Fixture();
    fixture.metric = (dayKey) => dayMetric(hrv: null, restingHr: null);
    fixture.series = const [];
    await _pump(tester, fixture, dayKey: '2026-11-26');
    expect(find.text(HrvDetailCopy.noReadingThisNight), findsOneWidget);
    expect(find.byType(HrvLineChart), findsNothing);
  });

  testWidgets('a failed read keeps the banner and the Retry action', (
    tester,
  ) async {
    await _pump(tester, Fixture()..dayFails = true, dayKey: '2026-11-28');
    expect(find.text(HrvDetailCopy.failedTitle), findsOneWidget);
    expect(find.text(HrvDetailCopy.retry), findsOneWidget);
    expect(find.text(HrvDetailCopy.notLoaded), findsOneWidget);
  });

  testWidgets('a saved day keeps the line and shows how old it is', (
    tester,
  ) async {
    final fixture = Fixture()
      ..offline = true
      ..lastSavedAt = DateTime.utc(2026, 11, 30, 2, 30);
    await _pump(tester, fixture);
    expect(find.text(HrvDetailCopy.offlineTitle), findsOneWidget);
    expect(find.byType(HrvLineChart), findsOneWidget);
    // The banner says it is saved; the numbers stay readable.
    expect(
      tester.widgetList<Opacity>(find.byType(Opacity)).map((o) => o.opacity),
      everyElement(1.0),
    );
  });

  testWidgets('a loading day draws the skeleton, not the line', (tester) async {
    final fixture = Fixture()..dayCompleter = Completer<DayMetric?>();
    final controller = fixture.put();
    Get.put<HrvDetailController>(controller);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 1000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 360,
          height: 1000,
          child: themed(TdMode.light, TdDayState.on, const HrvDetailView()),
        ),
      ),
    );
    await tester.pump();
    expect(controller.pageState, HrvDetailPageState.loading);
    expect(find.byType(HrvLineChart), findsNothing);
  });

  testWidgets('tapping a strip day reads that day', (tester) async {
    final fixture = Fixture();
    final controller = await _pump(tester, fixture);
    await tester.tap(find.text('27'));
    await tester.pumpAndSettle();
    expect(controller.selectedDayKey.value, '2026-11-27');
    verify(() => fixture.metrics.fetchDay('2026-11-27')).called(greaterThan(0));
  });

  testWidgets('the recovery row opens recovery for the day on screen', (
    tester,
  ) async {
    await _pump(
      tester,
      Fixture(),
      app: () => GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const HrvDetailView(),
        getPages: [
          GetPage<void>(
            name: Routes.recovery(todayKey),
            page: () => const Text('recovery page'),
          ),
          GetPage<void>(
            name: Routes.night(todayKey),
            page: () => const Text('sleep page'),
          ),
        ],
      ),
    );
    await tester.tap(find.text(HrvDetailCopy.recovery));
    await tester.pumpAndSettle();
    expect(find.text('recovery page'), findsOneWidget);

    Get.back<void>();
    await tester.pumpAndSettle();
    await tester.tap(find.text(HrvDetailCopy.sleep));
    await tester.pumpAndSettle();
    expect(find.text('sleep page'), findsOneWidget);
  });

  testWidgets('the resting hr row selects the trends tab', (tester) async {
    final shell = _MockShell();
    when(
      () => shell.open(
        any(),
        metric: any(named: 'metric'),
        dayKey: any(named: 'dayKey'),
      ),
    ).thenAnswer((_) async {});
    Get.put<ShellNavController>(shell);
    await _pump(tester, Fixture());
    await tester.tap(find.text(HrvDetailCopy.restingHr));
    await tester.pumpAndSettle();
    verify(
      () => shell.open(NavTab.trends, metric: 'rhr', dayKey: todayKey),
    ).called(1);
  });

  testWidgets('a drag across the line scrubs and clears on release', (
    tester,
  ) async {
    final controller = await _pump(tester, Fixture());
    final chart = find.byKey(HrvLineChart.viewKey);
    final element = tester.element(chart);
    final rect = tester.getRect(chart);
    final gesture = await tester.startGesture(
      Offset(rect.left + rect.width * 0.1, rect.center.dy),
    );

    await gesture.moveBy(Offset(rect.width * 0.12, 0));
    await tester.pump();
    expect(controller.scrubbing, isTrue);
    final first = controller.scrubIndex.value;

    for (var step = 0; step < 3; step++) {
      await gesture.moveBy(Offset(rect.width * 0.11, 0));
      await tester.pump();
    }

    expect(controller.scrubIndex.value, isNot(first));
    expect(controller.scrubBucket, isNotNull);
    expect(tester.element(chart), same(element));

    await gesture.up();
    await tester.pump();

    expect(controller.scrubbing, isFalse);
    expect(controller.scrubBucket, isNull);
  });

  testWidgets('a tap holds a reading and a second tap lets it go', (
    tester,
  ) async {
    final controller = await _pump(tester, Fixture());
    final rect = tester.getRect(find.byKey(HrvLineChart.viewKey));
    final first = Offset(rect.left + rect.width * 0.1, rect.center.dy);

    await tester.tapAt(first);
    await tester.pump();
    expect(controller.scrubValue, 40);

    await tester.tapAt(first);
    await tester.pump();
    expect(controller.scrubbing, isFalse);
  });

  testWidgets('the line is one spoken node that steps through readings', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, Fixture());
    final line = find.semantics.byPredicate(
      (node) => node.label.contains('ow 40, high 60 ms'),
    );
    expect(line, findsOne);
    expect(line.evaluate().single.value, contains('23:06'));

    tester.semantics.performAction(line, SemanticsAction.decrease);
    await tester.pump();
    expect(line.evaluate().single.value, contains('40'));
    expect(line.evaluate().single.value, contains('23:01'));
    handle.dispose();
  });

  test('a step of seven and a half minutes joins and a longer one splits', () {
    List<(int, int)> runs(List<int> seconds) => HrvLineChart.runsOf([
      for (final second in seconds)
        HrvChartPoint(
          at: istAt(23, 0, day: 29).add(Duration(seconds: second)),
          value: 50,
        ),
    ]).toList();
    expect(runs(const [0, 300, 600]), const [(0, 2)]);
    expect(runs(const [0, 450]), const [(0, 1)]);
    expect(runs(const [0, 451]), const [(0, 0), (1, 1)]);
  });

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: text at 1.6 fits a 320 dp phone', (
      tester,
    ) async {
      for (final fixture in [
        Fixture(),
        Fixture()
          ..series = const []
          ..metric = (_) => dayMetric(hrv: null),
      ]) {
        await _pump(
          tester,
          fixture,
          app: () => MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 700),
                textScaler: TextScaler.linear(1.6),
              ),
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 320,
                  height: 700,
                  child: themed(mode, TdDayState.on, const HrvDetailView()),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        resetGetx();
      }
    });
  }

  testWidgets('W, M, 6M and Y open the Trends HRV frame for the shown day', (
    tester,
  ) async {
    final shell = _MockShell();
    when(
      () => shell.open(
        any(),
        metric: any(named: 'metric'),
        dayKey: any(named: 'dayKey'),
        period: any(named: 'period'),
      ),
    ).thenAnswer((_) async {});
    Get.put<ShellNavController>(shell);
    await _pump(tester, Fixture(), dayKey: yesterdayKey);
    // The week strip also spells W and M, so look inside the bar.
    Finder tile(String label) => find.descendant(
      of: find.byType(HrvPeriodBar),
      matching: find.text(label),
    );

    for (final (label, period) in const [
      ('W', TrendPeriod.week),
      ('M', TrendPeriod.month),
      ('6M', TrendPeriod.sixMonths),
      ('Y', TrendPeriod.year),
    ]) {
      await tester.tap(tile(label));
      await tester.pumpAndSettle();
      verify(
        () => shell.open(
          NavTab.trends,
          metric: 'hrv',
          dayKey: yesterdayKey,
          period: period,
        ),
      ).called(1);
    }

    // Day is this page: tapping it opens nothing.
    await tester.tap(tile('Day'));
    await tester.pumpAndSettle();
    verifyNoMoreInteractions(shell);
  });

  group('a night far outside the usual band', () {
    // 27 to 90 ms against a 57 to 63 ms band: the scale the band alone set
    // drew the line through the controls around the chart.
    Fixture wide() => Fixture()
      ..normal = usual(low: 57, high: 63)
      ..series = [
        for (final (minute, value) in const [
          (1, 27.0),
          (3, 60.0),
          (5, 90.0),
          (8, 58.0),
        ])
          HealthSample(
            metric: HealthSeries.hrv,
            dayKey: todayKey,
            sampledAt: istAt(23, minute, day: 29),
            value: value,
          ),
      ];

    testWidgets('keep every reading and the band inside the plot', (
      tester,
    ) async {
      final controller = await _pump(tester, wide());
      final plot = HrvPlot(
        points: controller.chart,
        from: controller.chartFrom,
        to: controller.chartTo,
        low: controller.normalLow,
        high: controller.normalHigh,
        width: 320,
      );

      final ys = [for (final point in controller.chart) plot.y(point.value)];
      for (final y in ys) {
        expect(y, inInclusiveRange(HrvPlot.top, HrvPlot.bottom));
      }
      // The extremes are drawn apart, not pinned to an edge.
      expect(ys.reduce((a, b) => a > b ? a : b), lessThan(HrvPlot.bottom));
      expect(ys.reduce((a, b) => a < b ? a : b), greaterThan(HrvPlot.top));
      final band = plot.bandRect()!;
      expect(band.top, greaterThanOrEqualTo(HrvPlot.top));
      expect(band.bottom, lessThanOrEqualTo(HrvPlot.bottom));
      expect(band.height, lessThan(HrvPlot.bottom - HrvPlot.top));
    });

    testWidgets('draw nothing outside the chart box', (tester) async {
      final fixture = wide();
      final controller = fixture.put();
      Get.put<HrvDetailController>(controller);
      final boundary = GlobalKey();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 300);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: boundary,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: themed(
                  TdMode.light,
                  TdDayState.on,
                  HrvLineChart(controller: controller),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final box = tester.getRect(find.byType(HrvLineChart));
      final image = (await tester.runAsync(
        () =>
            (boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage(),
      ))!;
      final bytes = (await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      ))!;
      var inside = 0;
      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          final offset = (y * image.width + x) * 4;
          final white = bytes.getUint32(offset) == 0xFFFFFFFF; // r, g, b, a
          if (box.contains(Offset(x + 0.5, y + 0.5))) {
            if (!white) inside++;
          } else {
            expect(white, isTrue, reason: 'pixel $x,$y is outside the chart');
          }
        }
      }
      expect(inside, greaterThan(0));
    });

    testWidgets('keep the scrub point on the line inside the chart', (
      tester,
    ) async {
      final controller = await _pump(tester, wide());
      final rect = tester.getRect(find.byKey(HrvLineChart.viewKey));
      final dot = find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).shape == BoxShape.circle &&
            (widget.decoration! as BoxDecoration).border != null &&
            widget.constraints?.maxWidth == 12,
      );
      final gesture = await tester.startGesture(
        Offset(rect.left + rect.width * 0.05, rect.center.dy),
      );
      await gesture.moveBy(Offset(rect.width * 0.1, 0));
      await tester.pump();
      expect(controller.scrubbing, isTrue);

      for (var step = 0; step < 9; step++) {
        expect(dot, findsOneWidget);
        final at = tester.getRect(dot);
        expect(at.top, greaterThanOrEqualTo(rect.top));
        expect(at.bottom, lessThanOrEqualTo(rect.bottom));
        expect(at.left, greaterThanOrEqualTo(rect.left));
        expect(at.right, lessThanOrEqualTo(rect.right));
        await gesture.moveBy(Offset(rect.width * 0.12, 0));
        await tester.pump();
      }
      await gesture.up();
    });
  });

  group('HrvPlot', () {
    final from = DateTime.utc(2026, 11, 29, 23);
    final to = from.add(const Duration(minutes: 10));
    HrvPlot plot(
      List<double> values, {
      double? low,
      double? high,
      double width = 300,
    }) => HrvPlot(
      points: [
        for (final (index, value) in values.indexed)
          HrvChartPoint(
            at: from.add(Duration(minutes: index)),
            value: value,
          ),
      ],
      from: from,
      to: to,
      low: low,
      high: high,
      width: width,
    );

    test('a flat night sits mid plot', () {
      final flat = plot([52, 52, 52]);
      expect(flat.y(52), closeTo((HrvPlot.top + HrvPlot.bottom) / 2, 1e-9));
      expect(flat.bandRect(), isNull);
    });

    test('a barely moving night is not stretched to full height', () {
      final tiny = plot([52, 52.05, 52.1]);
      final spread = tiny.y(52) - tiny.y(52.1);
      expect(spread, lessThan((HrvPlot.bottom - HrvPlot.top) * 0.2));
      expect(tiny.y(52.1), greaterThan(HrvPlot.top));
      expect(tiny.y(52), lessThan(HrvPlot.bottom));
    });

    test('one outlier keeps the rest of the line and the band readable', () {
      final spiky = plot([55, 58, 56, 180], low: 50, high: 60);
      for (final value in [55.0, 58.0, 56.0, 180.0]) {
        expect(spiky.y(value), inInclusiveRange(HrvPlot.top, HrvPlot.bottom));
      }
      expect(spiky.y(180), greaterThan(HrvPlot.top));
      expect(spiky.bandRect()!.top, greaterThan(spiky.y(180)));
    });

    test('a reading past the band widens the domain instead of leaving', () {
      final low = plot([10, 20], low: 57, high: 63);
      expect(low.y(10), lessThanOrEqualTo(HrvPlot.bottom));
      expect(low.bandRect()!.top, greaterThanOrEqualTo(HrvPlot.top));
    });

    test('time maps across the margins and a touch reads the same share', () {
      final spread = plot([50, 60]);
      expect(spread.x(from), HrvPlot.inset);
      expect(spread.x(to), 300 - HrvPlot.inset);
      expect(spread.x(from.subtract(const Duration(hours: 1))), HrvPlot.inset);
      expect(spread.fractionAt(0), 0);
      expect(spread.fractionAt(300), 1);
      expect(
        spread.fractionAt(spread.x(from.add(const Duration(minutes: 5)))),
        closeTo(0.5, 1e-9),
      );
    });
  });
}
