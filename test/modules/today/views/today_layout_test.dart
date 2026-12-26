// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/dot_grid.dart';
import 'package:heliolytics/data/models/day_bundle.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/your_normal.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_copy.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';
import 'package:heliolytics/modules/today/views/today_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../today_test_support.dart';

Future<TodayController> _pump(
  WidgetTester tester,
  TodayFixture fixture, {
  double width = 360,
  double textScale = 1,
}) async {
  final size = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final controller = Get.put(fixture.put());
  addTearDown(() => Get.delete<TodayController>(force: true));
  await tester.pumpWidget(
    GetMaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: TdTapScope(child: child!),
      ),
      initialRoute: '/',
      getPages: [
        GetPage<void>(
          name: '/',
          page: () => themed(TdMode.light, TdDayState.on, const TodayView()),
        ),
        GetPage<void>(
          name: Routes.dayPattern,
          page: () => const Text('day page'),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Rect _card(WidgetTester tester, String caption) => tester.getRect(
  find.ancestor(of: find.text(caption), matching: find.byType(TodayCard)).first,
);

void main() {
  setUpAll(() async {
    registerFallbackValue(const DayBundle());
    await loadOpenPencilFonts();
  });
  tearDown(resetGetx);

  testWidgets('every recovery dot opens its day at 320 dp and 1.3x text', (
    tester,
  ) async {
    final controller = await _pump(
      tester,
      openPencilGoodMorning(),
      width: 320,
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);

    final dots = find.descendant(
      of: find.byType(DotGrid),
      matching: find.byType(TdDot),
    );
    expect(dots, findsNWidgets(TodayController.dotCount));
    for (var index = 0; index < TodayController.dotCount; index++) {
      final day = shiftDayKey(
        controller.displayedDayKey,
        index - (TodayController.dotCount - 1),
      );
      await tester.tap(dots.at(index));
      await tester.pumpAndSettle();
      expect(Get.currentRoute, Routes.day(day));
      Get.back<void>();
      await tester.pumpAndSettle();
    }
  });

  for (final scale in [1.0, 1.3, 1.6, 2.0]) {
    testWidgets('a past day keeps its battery whole at 320 dp, ${scale}x', (
      tester,
    ) async {
      await _pump(
        tester,
        openPencilPastDay(),
        width: 320,
        textScale: scale,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Back to today'), findsOneWidget);
      final level = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(TdTopBar),
          matching: find.textContaining('%'),
        ),
      );
      expect(
        level.size.width,
        greaterThanOrEqualTo(
          level.getMaxIntrinsicWidth(double.infinity).floorToDouble(),
        ),
      );
    });

    testWidgets('the sync strip and the pull row fit 320 dp, ${scale}x', (
      tester,
    ) async {
      const run = SyncRunSnapshot(phase: SyncPhase.fetching, progressPct: 61);
      final fixture = openPencilGoodMorning()
        ..syncRun = Rx(const SyncRunSnapshot());
      final controller = await _pump(
        tester,
        fixture,
        width: 320,
        textScale: scale,
      );
      controller.addSyncPull(TodayController.pullSyncThreshold);
      await tester.pump();
      expect(find.text(TodayCopy.releaseToSync), findsOneWidget);
      expect(tester.takeException(), isNull);

      controller.cancelSyncPull();
      fixture.syncRun!.value = run;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(TodayCopy.syncingRun(run)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('an activity row is a full finger target', (tester) async {
    await _pump(tester, openPencilGoodMorning());

    final row = tester.getRect(find.byType(TodayActivityRow).first);
    expect(row.height, greaterThanOrEqualTo(TdTap.minSize));
  });

  testWidgets('an evening tile reads as one item', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, openPencilEveningWindDownSoon());

    expect(find.bySemanticsLabel('Load\n12.4'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^35\nmin\n')), findsOneWidget);
    semantics.dispose();
  });

  for (final width in [320.0, 360.0, 412.0]) {
    testWidgets('score and verdict never overlap at 2x text, $width dp', (
      tester,
    ) async {
      await _pump(tester, openPencilGoodMorning(), width: width, textScale: 2);

      final score = tester.getRect(find.text('84'));
      final verdict = tester.getRect(find.byType(TdVerdict));
      expect(score.overlaps(verdict), isFalse);
      // The score stays the page's largest figure.
      expect(score.height, greaterThan(100));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the body tiles wrap instead of overlapping at 2x text', (
    tester,
  ) async {
    await _pump(tester, openPencilOffMorning(), width: 320, textScale: 2);

    final tiles = find.byType(TdSignal);
    final rects = [
      for (final tile in tiles.evaluate())
        tester.getRect(find.byWidget(tile.widget)),
    ];
    expect(rects, hasLength(5));
    expect(rects.map((rect) => rect.top).toSet().length, greaterThan(1));
    for (final tile in tiles.evaluate()) {
      final box = tester.getRect(find.byWidget(tile.widget));
      final texts = find.descendant(
        of: find.byWidget(tile.widget),
        matching: find.byType(Text),
      );
      final label = tester.getRect(texts.first);
      final value = tester.getRect(texts.last);
      expect(label.bottom, lessThanOrEqualTo(value.top));
      expect(value.right, lessThanOrEqualTo(box.right));
    }
  });

  for (final (name, fixture) in [
    ('a night', openPencilGoodMorning),
    ('no night', openPencilNoSleep),
  ]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('Sleep and Steps stay level with $name at ${scale}x', (
        tester,
      ) async {
        final data = fixture();
        final controller = await _pump(tester, data, textScale: scale);

        final sleep = _card(tester, 'SLEEP');
        final steps = _card(tester, 'STEPS');
        expect(sleep.top, steps.top);
        expect(sleep.bottom, steps.bottom);

        final night = controller.mainSleep;
        final value = tester.getRect(
          find.text(night == null ? 'No sleep' : '7h 46m'),
        );
        final count = tester.getRect(find.text('11,240'));
        expect(value.top, moreOrLessEquals(count.top));

        // No bar comes near the figure above it.
        final bars = find.descendant(
          of: find.ancestor(
            of: find.text('11,240'),
            matching: find.byType(TodayCard),
          ),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container &&
                widget.constraints?.maxHeight == TdSize.sp16,
          ),
        );
        expect(bars, findsWidgets);
        expect(
          tester.getRect(bars.first).top - count.bottom,
          greaterThanOrEqualTo(TdSize.sp8),
        );

        final foot = tester.getRect(
          find.text(night == null ? 'No session' : '22:58 – 06:44'),
        );
        final goal = tester.getRect(find.textContaining('% of '));
        expect(foot.bottom, moreOrLessEquals(goal.bottom));
      });
    }
  }

  testWidgets('large text stands the pair in one column', (tester) async {
    await _pump(tester, openPencilGoodMorning(), width: 320, textScale: 2);

    expect(
      _card(tester, 'STEPS').top,
      greaterThan(_card(tester, 'SLEEP').bottom),
    );
  });

  testWidgets('unbanded readings are shown but not judged', (tester) async {
    await _pump(
      tester,
      openPencilGoodMorning()
        ..normal = const YourNormal(
          dayKey: todayKey,
          baseline: YourNormalBaseline(nights: 2, of: 30),
          signals: [],
        ),
    );

    expect(find.text('No baseline yet'), findsOneWidget);
    expect(find.text('In range'), findsNothing);
    expect(
      tester
          .widgetList<TdSignal>(find.byType(TdSignal))
          .map((tile) => tile.tone),
      everyElement(SignalTone.normal),
    );
  });

  testWidgets('the app adds no note that repeats a chip or the date', (
    tester,
  ) async {
    await _pump(
      tester,
      openPencilNoReadiness()
        ..notes = const DayNotes(dayKey: todayKey, notes: {}),
    );

    expect(find.text('No score'), findsOneWidget);
    expect(find.byType(TdHandNote), findsNothing);
  });

  testWidgets('a stage the night did not have draws nothing', (tester) async {
    final session = SleepSession(
      startedAt: DateTime.utc(2026, 11, 29, 18),
      endedAt: DateTime.utc(2026, 11, 29, 23),
      score: 80,
      stagesTruncated: false,
      totalMins: 300,
      lightMins: 200,
      remMins: 0,
      deepMins: 100,
      wakeMins: 0,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          Center(
            child: SizedBox(
              width: 200,
              child: TodayStageStrip(session: session),
            ),
          ),
        ),
      ),
    );

    expect(
      find.descendant(
        of: find.byType(TodayStageStrip),
        matching: find.byType(Expanded),
      ),
      findsNWidgets(2),
    );
  });

  testWidgets('a changed step count of the same day fades', (tester) async {
    final fixture = openPencilGoodMorning();
    final controller = await _pump(tester, fixture);
    final metric = controller.day.value!;

    controller.day.value = dayMetric(metric.dayKey, steps: 12000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(find.text('11,240'), findsOneWidget);
    expect(find.text('12,000'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('11,240'), findsNothing);
  });

  testWidgets('Start workout is the quiet button', (tester) async {
    await _pump(tester, openPencilGoodMorning());

    expect(
      tester
          .widget<TdButton>(find.widgetWithText(TdButton, 'Start workout'))
          .kind,
      ButtonKind.secondary,
    );
  });
}
