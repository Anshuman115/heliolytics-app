// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/modules/night/views/night_copy.dart';
import 'package:heliolytics/modules/night/views/night_hero.dart';
import 'package:heliolytics/modules/night/views/night_links.dart';
import 'package:heliolytics/modules/night/views/night_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../night_test_support.dart';

Future<NightController> _pump(
  WidgetTester tester,
  NightFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 864);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 864),
        child: themed(mode, TdDayState.on, const NightView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('a good night draws the hero, timeline and stage minutes', (
      tester,
    ) async {
      await _pump(tester, NightFixture.good(), mode: mode);

      expect(find.text('Night'), findsOneWidget);
      expect(find.text('SLEEP'), findsOneWidget);
      expect(find.text('Mon 30 Nov'), findsOneWidget);
      expect(find.text('Plan'), findsOneWidget);
      expect(find.text('86'), findsOneWidget);
      expect(find.text('SLEPT'), findsOneWidget);
      expect(find.text('7h 46m'), findsOneWidget);
      expect(find.text('95% efficient'), findsOneWidget);
      expect(find.text('vs prior 30 days'), findsOneWidget);
      expect(find.text('+9'), findsOneWidget);
      expect(find.text('SLEEP CYCLE'), findsOneWidget);
      expect(find.text('22:58'), findsOneWidget);
      expect(find.text('06:44'), findsOneWidget);
      expect(find.text('STAGES'), findsOneWidget);
      expect(find.text('Deep'), findsOneWidget);
      expect(find.text('REM'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Awake'), findsOneWidget);
      expect(find.text('1h 38m'), findsOneWidget);
      expect(find.text('1h 52m'), findsOneWidget);
      expect(find.text('3h 51m'), findsOneWidget);
      expect(find.text('25m'), findsOneWidget);
      expect(find.text('In bed'), findsOneWidget);
      expect(find.text('8h 11m'), findsOneWidget);
      expect(find.text('Wakes'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Naps'), findsOneWidget);
      expect(find.text('None'), findsOneWidget);
      expect(find.text('SLEEP STRESS'), findsOneWidget);
      expect(find.text('During sleep'), findsOneWidget);
      expect(find.text('Low'), findsOneWidget);
      expect(find.text('6h 40m'), findsOneWidget);
      expect(find.text('Med'), findsOneWidget);
      expect(find.text('1h 06m'), findsOneWidget);
      expect(find.text('High'), findsOneWidget);
      expect(find.text('0m'), findsOneWidget);
      expect(find.text('Vitals'), findsOneWidget);
      expect(find.text('Breathing'), findsOneWidget);
      expect(find.text('Regularity'), findsOneWidget);
      expect(find.text('NAPS'), findsNothing);
      expect(find.text('No stage timeline'), findsNothing);
      expect(find.text('Not worn'), findsNothing);
    });

    testWidgets('a broken night draws its note', (tester) async {
      await _pump(tester, NightFixture.broken(), mode: mode);

      expect(find.text('Thu 3 Dec'), findsOneWidget);
      expect(find.text('58'), findsOneWidget);
      expect(find.text('6h 02m'), findsOneWidget);
      expect(find.text('90% efficient'), findsOneWidget);
      expect(find.text('\u221221'), findsOneWidget);
      expect(find.text('woke 4 times'), findsOneWidget);
      expect(find.text('00:48'), findsOneWidget);
      expect(find.text('06:50'), findsOneWidget);
      expect(find.text('52m'), findsOneWidget);
      expect(find.text('1h 10m'), findsOneWidget);
      expect(find.text('3h 20m'), findsOneWidget);
      expect(find.text('40m'), findsOneWidget);
      expect(find.text('6h 42m'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('4h 52m'), findsOneWidget);
      expect(find.text('1h 04m'), findsOneWidget);
      expect(find.text('6m'), findsOneWidget);
    });

    testWidgets('a night with naps lists each nap', (tester) async {
      await _pump(tester, NightFixture.withNaps(), mode: mode);

      expect(find.text('86'), findsOneWidget);
      expect(find.text('NAPS'), findsOneWidget);
      expect(find.text('14:05 \u2013 14:47'), findsOneWidget);
      expect(find.text('42m'), findsOneWidget);
      expect(find.text('16:20 \u2013 16:55'), findsOneWidget);
      expect(find.text('35m'), findsOneWidget);
    });

    testWidgets('a cut timeline says where it ends', (tester) async {
      await _pump(tester, NightFixture.cutTimeline(), mode: mode);

      expect(find.text('86'), findsOneWidget);
      expect(find.text('22:58'), findsOneWidget);
      expect(find.text('Timeline ends 04:50'), findsOneWidget);
      expect(find.byIcon(TdIcons.triangleAlert), findsOneWidget);
    });

    testWidgets('a night without stages draws the dashes', (tester) async {
      await _pump(tester, NightFixture.noTimeline(), mode: mode);

      expect(find.text('No stage timeline'), findsOneWidget);
      expect(find.text('Deep'), findsOneWidget);
      expect(find.text('In bed'), findsOneWidget);
      expect(find.text('8h 11m'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('22:58'), findsNothing);
    });

    testWidgets('a night without a session does not claim the strap was off', (
      tester,
    ) async {
      await _pump(tester, NightFixture.notWorn(), mode: mode);

      expect(find.text('Tue 1 Dec'), findsOneWidget);
      expect(find.text('No sleep'), findsOneWidget);
      expect(find.text('No sleep recorded this night.'), findsOneWidget);
      expect(find.text('Wear it tonight'), findsNothing);
      expect(find.byIcon(TdIcons.moon), findsNothing);
      expect(find.text('In bed'), findsOneWidget);
      expect(find.text('Wakes'), findsOneWidget);
      expect(find.text('Naps'), findsOneWidget);
      expect(find.text('\u2014'), findsNWidgets(3));
      expect(find.text('SLEEP CYCLE'), findsNothing);
      expect(find.text('Vitals'), findsNothing);
    });

    testWidgets('a failed load offers a retry', (tester) async {
      await _pump(tester, NightFixture.failed(), mode: mode);

      expect(find.text('Night unavailable'), findsOneWidget);
      expect(find.text("Couldn't load this night"), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('SLEEP'), findsOneWidget);
      expect(find.text('\u2014'), findsOneWidget);
      expect(find.text('Plan'), findsOneWidget);
      expect(find.text('Vitals'), findsOneWidget);
      expect(find.text('Breathing'), findsOneWidget);
      expect(find.text('Regularity'), findsOneWidget);
      expect(find.text('Nothing to show.'), findsOneWidget);
      expect(find.text('check your connection'), findsOneWidget);
    });
  }

  testWidgets('loading draws only the title', (tester) async {
    final controller = await _pump(tester, NightFixture.loading());
    expect(find.text('Night'), findsOneWidget);
    expect(find.text('SLEEP'), findsNothing);
    expect(find.text('STAGES'), findsNothing);
    expect(find.text('Vitals'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.onClose();
    Get.reset();
  });

  testWidgets('the vitals pill opens the day page', (tester) async {
    final controller = await _pump(tester, NightFixture.good());
    expect(controller.pageState, NightPageState.goodNight);
    expect(controller.dayKey, nightDayKey);
  });

  testWidgets('the hero keeps no plan pill', (tester) async {
    await _pump(tester, NightFixture.good());

    expect(
      find.descendant(of: find.byType(NightHero), matching: find.text('Plan')),
      findsNothing,
    );
    expect(
      find.descendant(of: find.byType(NightLinks), matching: find.text('Plan')),
      findsOneWidget,
    );
  });

  Future<void> pumpRouted(WidgetTester tester, NightFixture fixture) async {
    fixture.put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 864);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/',
        getPages: [
          GetPage<void>(
            name: '/',
            page: () => SizedBox.fromSize(
              size: const Size(360, 864),
              child: themed(TdMode.light, TdDayState.on, const NightView()),
            ),
          ),
          GetPage<void>(
            name: Routes.healthBreathing,
            page: () => const Text('breathing page'),
          ),
          GetPage<void>(
            name: Routes.healthRegularity,
            page: () => const Text('regularity page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the breathing pill opens breathing', (tester) async {
    await pumpRouted(tester, NightFixture.good());

    await tester.tap(find.text('Breathing'));
    await tester.pumpAndSettle();

    expect(find.text('breathing page'), findsOneWidget);
  });

  testWidgets('the regularity pill opens regularity', (tester) async {
    await pumpRouted(tester, NightFixture.good());

    await tester.tap(find.text('Regularity'));
    await tester.pumpAndSettle();

    expect(find.text('regularity page'), findsOneWidget);
  });

  testWidgets('a nap without stages shows its length and no stage strip', (
    tester,
  ) async {
    final start = DateTime(2026, 12, 8, 0, 46);
    final staged = NightFixture.withNaps().summary!.napSessions.first;
    Finder strips() => find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == '_NapStrip',
    );
    await _pump(
      tester,
      NightFixture.withNaps([
        staged,
        SleepSession(
          startedAt: start,
          endedAt: start.add(const Duration(minutes: 17)),
          score: null,
          totalMins: 17,
          deepMins: 0,
          remMins: 0,
          lightMins: 0,
          wakeMins: 0,
          stagesTruncated: false,
        ),
      ]),
    );

    expect(find.text(NightCopy.duration(17)), findsOneWidget);
    expect(strips(), findsOneWidget);
  });

  testWidgets('a day with only a nap still lists it', (tester) async {
    final naps = NightFixture.withNaps().summary!.napSessions;
    final fixture = NightFixture.notWorn();
    final controller = await _pump(tester, fixture);
    when(() => fixture.trends.sleepDay(fixture.dayKey)).thenAnswer(
      (_) async => SleepDaySummary(
        dayKey: fixture.dayKey,
        naps: naps.length,
        napSessions: naps,
      ),
    );

    await controller.load();
    await tester.pumpAndSettle();

    expect(controller.pageState, NightPageState.notWorn);
    expect(find.text('NAPS'), findsOneWidget);
    expect(find.text('42m'), findsOneWidget);
    expect(find.text('No night sleep recorded'), findsOneWidget);
    expect(find.text('Not worn'), findsNothing);
  });
}
