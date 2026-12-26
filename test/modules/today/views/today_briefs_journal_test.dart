// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/briefs.dart';
import 'package:heliolytics/data/models/day_bundle.dart';
import 'package:heliolytics/data/services/ai/briefs_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/journal/views/journal_copy.dart';
import 'package:heliolytics/modules/journal/views/journal_today_row.dart';
import 'package:heliolytics/modules/today/controllers/today_briefs_controller.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_brief_card.dart';
import 'package:heliolytics/modules/today/views/today_hero.dart';
import 'package:heliolytics/modules/today/views/today_sleep_steps.dart';
import 'package:heliolytics/modules/today/views/today_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../../../support/memory_settings.dart';
import '../../journal/journal_test_support.dart';
import '../today_test_support.dart';

class _MockBriefs extends Mock implements BriefsService {}

const _both = Briefs(
  dayKey: todayKey,
  morning: Brief(text: 'You slept well. [Read](https://example.test) more.'),
  week: Brief(text: 'A steady week.'),
);

void main() {
  setUpAll(() {
    loadOpenPencilFonts();
    registerFallbackValue(const DayBundle());
  });
  setUp(openMemorySettings);
  tearDown(resetGetx);

  Future<TodayFixture> pump(
    WidgetTester tester, {
    Future<Briefs> Function()? briefs,
    JournalFixture? journal,
    String? initialDayKey,
    DateTime? now,
    Size size = const Size(360, 1600),
    double textScale = 1,
    VoidCallback? onOpenAsk,
    bool settle = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final fixture = TodayFixture()..now = now;
    if (initialDayKey != null) fixture.initialDayKey = initialDayKey;
    final today = Get.put(fixture.put());
    addTearDown(resetGetx);
    if (briefs != null) {
      final service = _MockBriefs();
      when(() => service.fetchDay(any())).thenAnswer((_) => briefs());
      Get.put(
        TodayBriefsController(
          service: service,
          connectivity: fixture.connectivity,
          today: fixture.dayKeyService.today,
          syncRun: Rx(const SyncRunSnapshot()),
        ),
      );
    }
    if (journal != null) {
      journal.register();
      Get.put(journal.row(today.selectedDayKey));
    }
    await tester.pumpWidget(
      GetMaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          TodayView(onOpenAsk: onOpenAsk),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump();
    }
    return fixture;
  }

  double gapUnderHero(WidgetTester tester) =>
      tester.getTopLeft(find.byType(TodaySleepSteps)).dy -
      tester.getBottomLeft(find.byType(TodayHero)).dy;

  testWidgets('no brief, an old server and a failed read leave no gap', (
    tester,
  ) async {
    await pump(tester);
    final plain = gapUnderHero(tester);
    resetGetx();

    for (final briefs in <Future<Briefs> Function()>[
      () async => const Briefs(dayKey: todayKey),
      () async => throw const ApiException(
        type: ApiFailureType.notFound,
        path: '/api/briefs',
        statusCode: 404,
      ),
      () async => throw noAnswer,
    ]) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, briefs: briefs);
      expect(gapUnderHero(tester), plain);
      expect(find.byType(TodayBriefCard), findsNothing);
      resetGetx();
    }
  });

  testWidgets('the briefs sit under Recovery and the journal row', (
    tester,
  ) async {
    var asked = 0;
    await pump(
      tester,
      briefs: () async => _both,
      journal: JournalFixture(),
      onOpenAsk: () => asked++,
    );
    double top(Finder finder) => tester.getTopLeft(finder).dy;

    expect(
      top(find.byType(TodayHero)),
      lessThan(top(find.byType(JournalTodayRow))),
    );
    expect(
      top(find.byType(JournalTodayRow)),
      lessThan(top(find.byType(TodayBriefCard).first)),
    );
    expect(
      top(find.byType(TodayBriefCard).last),
      lessThan(top(find.byType(TodaySleepSteps))),
    );
    // Shown as written: nothing in it is a link.
    expect(find.text(_both.morning!.text), findsOneWidget);

    await tester.tap(find.byType(TodayBriefCard).first);
    expect(asked, 1);
  });

  testWidgets('an older day has its own note and no brief', (tester) async {
    final journal = JournalFixture()
      ..store(yesterdayKey, tags: ['travel'])
      ..store(todayKey, tags: ['ill']);
    await pump(
      tester,
      briefs: () async => _both,
      journal: journal,
      initialDayKey: yesterdayKey,
    );

    expect(find.byType(TodayBriefCard), findsNothing);
    expect(find.text('Travel'), findsOneWidget);
    Get.find<TodayController>().showNextDay();
    await tester.pumpAndSettle();
    expect(find.text('Ill'), findsOneWidget);
    expect(find.byType(TodayBriefCard), findsNWidgets(2));
  });

  testWidgets('a brief being written leaves once the reads end', (
    tester,
  ) async {
    await pump(
      tester,
      briefs: () async => const Briefs(dayKey: todayKey, writing: true),
      settle: false,
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(TodayBriefWriting), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 20));
    await tester.pump();
    expect(find.byType(TodayBriefWriting), findsNothing);
  });

  testWidgets('the evening keeps the week and drops the morning', (
    tester,
  ) async {
    await pump(
      tester,
      briefs: () async => _both,
      journal: JournalFixture(),
      now: istAt(21, 30),
    );

    expect(find.text('A steady week.'), findsOneWidget);
    expect(find.text(_both.morning!.text), findsNothing);
    expect(find.text(JournalCopy.addNote), findsOneWidget);
  });

  testWidgets('the briefs and the row fit 320 wide with large text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 900);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final journal = JournalFixture()
      ..register()
      ..saveError = noAnswer
      ..store(todayKey, tags: ['late_caffeine', 'x' * 24, 'stressed']);
    final entry = journal.entry(todayKey);
    await tester.pump();
    entry.toggle('ill');
    await entry.save();
    final row = Get.put(journal.row(todayKey.obs));
    await tester.pumpWidget(
      GetMaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          Column(
            children: [
              JournalTodayRow(controller: row),
              TodayBriefCard(caption: 'THIS MORNING', text: 'word ' * 60),
              const TodayBriefWriting(),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(JournalCopy.notSaved), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
