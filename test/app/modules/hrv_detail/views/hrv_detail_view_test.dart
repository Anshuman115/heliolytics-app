// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/modules/hrv_detail/controllers/hrv_detail_controller.dart';
import 'package:heliolytics/app/modules/hrv_detail/views/hrv_detail_chart.dart';
import 'package:heliolytics/app/modules/hrv_detail/views/hrv_detail_copy.dart';
import 'package:heliolytics/app/modules/hrv_detail/views/hrv_detail_view.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../../support/getx_test_helpers.dart';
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

Future<void> _loadAppFonts() async {
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    if (!const {'Space Grotesk', 'Caveat', 'Space Mono'}.contains(family)) {
      continue;
    }
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

void main() {
  setUpAll(() async {
    await _loadAppFonts();
    registerFallbackValue(NavTab.today);
  });
  tearDown(resetGetx);

  testWidgets('a served day draws the line and its three tiles', (tester) async {
    await _pump(tester, Fixture());
    expect(find.byType(HrvLineChart), findsOneWidget);
    expect(find.text(HrvDetailCopy.failedTitle), findsNothing);
    expect(find.text('44\u201360'), findsOneWidget);
    expect(find.text('51'), findsOneWidget);
    expect(find.text('+2'), findsOneWidget);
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
}
