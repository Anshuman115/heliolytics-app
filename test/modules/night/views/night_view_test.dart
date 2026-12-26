// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/modules/night/views/night_copy.dart';
import 'package:heliolytics/modules/night/views/night_hero.dart';
import 'package:heliolytics/modules/night/views/night_links.dart';
import 'package:heliolytics/modules/night/views/night_naps.dart';
import 'package:heliolytics/modules/night/views/night_signals.dart';
import 'package:heliolytics/modules/night/views/night_stages.dart';
import 'package:heliolytics/modules/night/views/night_style.dart';
import 'package:heliolytics/modules/night/views/night_timeline.dart';
import 'package:heliolytics/modules/night/views/night_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../night_test_support.dart';

Future<NightController> _pump(
  WidgetTester tester,
  NightFixture fixture, {
  TdMode mode = TdMode.light,
  Size size = const Size(360, 864),
  double textScale = 1,
}) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: size,
        child: themed(mode, TdDayState.on, const NightView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

/// Draws the good night from its session, with the slower figures still out.
void _showSessionOnly(NightController controller, NightFixture fixture) {
  controller.detailsPending.value = true;
  controller.summary.value = SleepDaySummary(
    dayKey: nightDayKey,
    score: 86,
    totalMins: 466,
    wakeEvents: 2,
    deepMins: 98,
    remMins: 112,
    lightMins: 231,
    awakeMins: 25,
    startedAt: fixture.summary!.startedAt,
    endedAt: fixture.summary!.endedAt,
    stages: fixture.summary!.stages,
  );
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
      // Each stage names its timeline lane and its total.
      expect(find.text('Deep'), findsNWidgets(2));
      expect(find.text('REM'), findsNWidgets(2));
      expect(find.text('Light'), findsNWidgets(2));
      expect(find.text('Awake'), findsNWidgets(2));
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
      expect(find.text('Medium'), findsOneWidget);
      expect(find.text('1h 06m'), findsOneWidget);
      expect(find.text('High'), findsOneWidget);
      expect(find.text('0m'), findsOneWidget);
      expect(find.text('Vitals'), findsOneWidget);
      expect(find.text('Breathing'), findsOneWidget);
      expect(find.text('Regularity'), findsOneWidget);
      expect(find.text('NAPS'), findsNothing);
      expect(find.text('No stages recorded'), findsNothing);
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
      expect(find.text('Stages recorded until 04:50'), findsOneWidget);
      // The lanes are named, as are the totals.
      for (final stage in ['Awake', 'REM', 'Light', 'Deep']) {
        expect(find.text(stage), findsNWidgets(2));
      }
      expect(find.byIcon(TdIcons.triangleAlert), findsOneWidget);
    });

    testWidgets('a night without stages draws the dashes', (tester) async {
      await _pump(tester, NightFixture.noTimeline(), mode: mode);

      expect(find.text('No stages recorded'), findsOneWidget);
      expect(find.byType(NightDashes), findsOneWidget);
      expect(find.text('\u2014'), findsNWidgets(4));
      expect(find.text('Deep'), findsOneWidget);
      expect(find.text('In bed'), findsOneWidget);
      expect(find.text('8h 11m'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('22:58'), findsOneWidget);
      expect(find.text('06:44'), findsOneWidget);
      expect(find.text('01:33'), findsNothing);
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

  /// The filled boxes below [root], by their colour.
  List<Rect> fills(WidgetTester tester, Finder root, Color color) => [
    for (final element
        in find
            .descendant(of: root, matching: find.byType(DecoratedBox))
            .evaluate())
      if (((element.widget as DecoratedBox).decoration as BoxDecoration)
              .color ==
          color)
        tester.getRect(find.byWidget(element.widget)),
  ];

  testWidgets('a nap without stages shows its length and no stage strip', (
    tester,
  ) async {
    final start = DateTime(2026, 12, 8, 0, 46);
    final staged = NightFixture.withNaps().summary!.napSessions.first;
    final colors = TdColors.of(TdMode.light, TdDayState.on);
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
    expect(find.text('No stages recorded'), findsOneWidget);
    // Only the staged nap draws a strip.
    expect(fills(tester, find.byType(NightNaps), colors.dg), hasLength(1));
  });

  testWidgets('each stage total draws its share at the full track height', (
    tester,
  ) async {
    await _pump(tester, NightFixture.good());
    final colors = TdColors.of(TdMode.light, TdDayState.on);
    final card = find.byType(NightStages);

    final light = fills(tester, card, colors.dl).single;
    final deep = fills(tester, card, colors.dg).single;
    final awake = fills(tester, card, colors.ac).single;
    for (final fill in [light, deep, awake]) {
      expect(fill.height, 10);
      expect(fill.left, light.left);
    }
    expect(deep.width / light.width, closeTo(98 / 231, 0.001));
    expect(awake.top, lessThan(light.top));
    expect(light.top, lessThan(deep.top));
  });

  testWidgets('a stage of zero minutes reads 0m with no fill, a missing one a '
      'dash', (tester) async {
    await _pump(
      tester,
      NightFixture.of(
        SleepDaySummary(
          dayKey: nightDayKey,
          deepMins: 0,
          lightMins: 200,
          awakeMins: 12,
          startedAt: DateTime.utc(2026, 11, 29, 17),
          endedAt: DateTime.utc(2026, 11, 30, 1),
          stages: [
            SleepStagePoint(
              start: DateTime.utc(2026, 11, 29, 17),
              end: DateTime.utc(2026, 11, 30, 1),
              type: 4,
            ),
          ],
        ),
      ),
    );
    final colors = TdColors.of(TdMode.light, TdDayState.on);
    final card = find.byType(NightStages);

    expect(find.descendant(of: card, matching: find.text('0m')), findsOne);
    expect(find.descendant(of: card, matching: find.text('\u2014')), findsOne);
    expect(fills(tester, card, colors.dg), isEmpty);
    expect(fills(tester, card, colors.df), isEmpty);
    expect(fills(tester, card, colors.ac), hasLength(1));
  });

  testWidgets('the lane bars and clocks sit at their real times', (
    tester,
  ) async {
    await _pump(
      tester,
      NightFixture.of(
        SleepDaySummary(
          dayKey: nightDayKey,
          // 22:00 to 07:00 in IST, deep from 01:00 to 04:00.
          startedAt: DateTime.utc(2026, 11, 29, 16, 30),
          endedAt: DateTime.utc(2026, 11, 30, 1, 30),
          stages: [
            SleepStagePoint(
              start: DateTime.utc(2026, 11, 29, 19, 30),
              end: DateTime.utc(2026, 11, 29, 22, 30),
              type: 5,
            ),
          ],
        ),
      ),
    );
    final colors = TdColors.of(TdMode.light, TdDayState.on);
    final bar = fills(tester, find.byType(NightTimeline), colors.dg).single;

    expect(tester.getCenter(find.text('01:00')).dx, closeTo(bar.left, 1));
    expect(tester.getCenter(find.text('04:00')).dx, closeTo(bar.right, 2));
    expect(tester.getCenter(find.text('Deep').first).dy, bar.center.dy);
  });

  testWidgets('a cut night and a night without stages keep their naps', (
    tester,
  ) async {
    await _pump(tester, NightFixture.cutWithNap());
    expect(find.text('Stages recorded until 04:50'), findsOneWidget);
    expect(find.text('NAPS'), findsOneWidget);
    // This night serves no Awake total.
    expect(find.text('\u2014'), findsOneWidget);
    expect(find.text('14:05 \u2013 14:47'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await Get.delete<NightController>();
    await _pump(
      tester,
      NightFixture.of(
        SleepDaySummary(
          dayKey: nightDayKey,
          startedAt: DateTime.utc(2026, 11, 29, 17),
          endedAt: DateTime.utc(2026, 11, 30, 1),
          naps: 1,
          napSessions: [NightFixture.withNaps().summary!.napSessions.first],
        ),
      ),
    );
    expect(find.text('No stages recorded'), findsOneWidget);
    expect(find.text('NAPS'), findsOneWidget);
  });

  testWidgets('the end line stands where the recorded stages stop', (
    tester,
  ) async {
    final colors = TdColors.of(TdMode.light, TdDayState.on);
    Finder line() => find.descendant(
      of: find.byType(NightTimeline),
      matching: find.byWidgetPredicate(
        (widget) => widget is ColoredBox && widget.color == colors.df,
      ),
    );
    await _pump(tester, NightFixture.cutTimeline());

    final box = tester.getRect(line());
    final axisLeft = tester.getTopLeft(find.text('22:58')).dx;
    final axisRight = tester.getTopRight(find.text('06:44')).dx;
    // 22:58 to 04:50 is 352 of the session's 466 minutes.
    expect(
      box.left,
      closeTo(axisLeft + (axisRight - axisLeft) * 352 / 466, 0.5),
    );
    expect(box.top, lessThan(tester.getCenter(find.text('Awake').first).dy));
    expect(
      box.bottom,
      greaterThan(tester.getCenter(find.text('Deep').first).dy),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await Get.delete<NightController>();
    await _pump(tester, NightFixture.good());
    expect(line(), findsNothing);
  });

  for (final (width, scale) in [(320.0, 1.3), (320.0, 2.0), (412.0, 1.3)]) {
    testWidgets('the short timelines fit ${width.round()} dp at $scale text', (
      tester,
    ) async {
      for (final fixture in [
        NightFixture.cutWithNap(),
        NightFixture.noTimeline(),
      ]) {
        await _pump(tester, fixture, size: Size(width, 864), textScale: scale);
        expect(tester.takeException(), isNull);
        for (final text in find.byType(Text).evaluate()) {
          final box = tester.getRect(find.byWidget(text.widget));
          expect(box.right, lessThanOrEqualTo(width), reason: '$text');
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await Get.delete<NightController>();
      }
    });
  }

  testWidgets('a cut nap skips the stages it lacks and says so', (
    tester,
  ) async {
    final start = DateTime.utc(2026, 11, 30, 9);
    await _pump(
      tester,
      NightFixture.withNaps([
        SleepSession(
          startedAt: start,
          endedAt: start.add(const Duration(minutes: 40)),
          score: null,
          totalMins: 40,
          deepMins: 0,
          remMins: 0,
          lightMins: 22,
          wakeMins: 5,
          stagesTruncated: true,
        ),
      ]),
    );
    final colors = TdColors.of(TdMode.light, TdDayState.on);
    final card = find.byType(NightNaps);

    expect(find.text('40m'), findsOneWidget);
    expect(find.text('Light 22m \u00b7 Stages incomplete'), findsOneWidget);
    expect(fills(tester, card, colors.dl), hasLength(1));
    for (final color in [colors.dg, colors.df, colors.ac]) {
      expect(fills(tester, card, color), isEmpty);
    }
  });

  for (final (size, scale) in [
    (const Size(320, 700), 2.0),
    (const Size(360, 864), 1.3),
    (const Size(412, 915), 2.0),
  ]) {
    testWidgets(
      'a ten hour night fits ${size.width.round()} dp at $scale text',
      (tester) async {
        final good = NightFixture.good().summary!;
        await _pump(
          tester,
          NightFixture.of(
            SleepDaySummary(
              dayKey: nightDayKey,
              score: 100,
              totalMins: 600,
              efficiencyPct: 95,
              inBedMins: 620,
              awakeMins: 20,
              wakeEvents: 2,
              deepMins: 98,
              remMins: 112,
              lightMins: 600,
              startedAt: good.startedAt,
              endedAt: good.startedAt!.add(const Duration(minutes: 620)),
              stages: good.stages,
              sleepStress: good.sleepStress,
              vsPrior30Score: 9,
            ),
          ),
          size: size,
          textScale: scale,
        );

        expect(tester.takeException(), isNull);
        final hero = tester.getRect(find.byType(NightHero));
        final slept = tester.getRect(
          find.descendant(
            of: find.byType(NightHero),
            matching: find.text('10h 00m'),
          ),
        );
        final score = tester.getRect(find.text('100'));
        expect(hero.contains(slept.topLeft), isTrue);
        expect(hero.contains(slept.bottomRight), isTrue);
        expect(hero.contains(score.centerRight), isTrue);
        expect(score.overlaps(slept), isFalse);
        for (final text in find.byType(Text).evaluate()) {
          final box = tester.getRect(find.byWidget(text.widget));
          expect(box.right, lessThanOrEqualTo(size.width), reason: '$text');
        }
      },
    );
  }

  testWidgets('a screen reader hears each figure with its name', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, NightFixture.good(), size: const Size(360, 1200));

    expect(find.bySemanticsLabel('Sleep score 86'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^SLEPT\n7h 46m')), findsOneWidget);
    expect(
      find.bySemanticsLabel('Sleep cycle, 22:58 to 06:44'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Awake\n25m'), findsOneWidget);
    expect(find.bySemanticsLabel('REM\n1h 52m'), findsOneWidget);
    expect(find.bySemanticsLabel('Light\n3h 51m'), findsOneWidget);
    expect(find.bySemanticsLabel('Deep\n1h 38m'), findsOneWidget);
    expect(find.bySemanticsLabel('In bed, 8h 11m'), findsOneWidget);
    expect(find.bySemanticsLabel('Naps, None'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the slower reads draw bars, not missing values', (tester) async {
    final fixture = NightFixture.good();
    final controller = await _pump(tester, fixture);
    _showSessionOnly(controller, fixture);
    await tester.pumpAndSettle();
    final height = tester.getSize(find.byType(NightSignals)).height;

    expect(find.text('\u2014'), findsNothing);
    expect(find.text('86'), findsOneWidget);
    expect(find.byType(TdSkeleton), findsNWidgets(6));

    controller.detailsPending.value = false;
    controller.summary.value = fixture.summary;
    await tester.pumpAndSettle();
    expect(find.byType(TdSkeleton), findsNothing);
    expect(find.text('8h 11m'), findsOneWidget);
    expect(tester.getSize(find.byType(NightSignals)).height, height);
  });

  Finder inHero(Finder finder) =>
      find.descendant(of: find.byType(NightHero), matching: finder);

  for (final reduced in [false, true]) {
    testWidgets(
      'the figures that land ${reduced ? 'replace' : 'fade over'} their bars '
      'on the same page',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: reduced);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        final fixture = NightFixture.good();
        final controller = await _pump(tester, fixture);
        _showSessionOnly(controller, fixture);
        await tester.pumpAndSettle();
        final hero = tester.element(find.byType(NightHero));
        expect(inHero(find.byType(TdSkeleton)), findsNWidgets(2));
        expect(inHero(find.text('95% efficient')), findsNothing);

        controller.detailsPending.value = false;
        controller.summary.value = fixture.summary;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 75));

        expect(tester.element(find.byType(NightHero)), same(hero));
        expect(inHero(find.text('95% efficient')), findsOneWidget);
        expect(inHero(find.text('+9')), findsOneWidget);
        expect(
          inHero(find.byType(TdSkeleton)),
          reduced ? findsNothing : findsNWidgets(2),
        );
        expect(tester.binding.hasScheduledFrame, !reduced);
        final place = tester.getRect(inHero(find.text('95% efficient')));

        await tester.pumpAndSettle();
        expect(tester.getRect(inHero(find.text('95% efficient'))), place);
        expect(find.byType(TdSkeleton), findsNothing);
        expect(tester.element(find.byType(NightHero)), same(hero));
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('the link rows stand a finger apart at $scale text', (
      tester,
    ) async {
      await _pump(tester, NightFixture.good(), textScale: scale);

      final rows =
          tester
              .widgetList<TdPill>(
                find.descendant(
                  of: find.byType(NightLinks),
                  matching: find.byType(TdPill),
                ),
              )
              .map((pill) => tester.getCenter(find.byWidget(pill)).dy)
              .toSet()
              .toList()
            ..sort();
      expect(rows.length, greaterThan(1));
      for (var row = 1; row < rows.length; row++) {
        expect(rows[row] - rows[row - 1], greaterThanOrEqualTo(TdTap.minReach));
      }
    });
  }
}
