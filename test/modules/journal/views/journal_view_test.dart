// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/models/journal.dart';
import 'package:heliolytics/data/services/storage/journal_draft_storage.dart';
import 'package:heliolytics/modules/journal/views/journal_copy.dart';
import 'package:heliolytics/modules/journal/views/journal_parts.dart';
import 'package:heliolytics/modules/journal/views/journal_sheet.dart';
import 'package:heliolytics/modules/journal/views/journal_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../../../support/memory_settings.dart';
import '../journal_test_support.dart';

const _effects = JournalEffects(
  effects: [
    JournalEffect(
      tag: 'late_caffeine',
      withNights: 12,
      otherNights: 60,
      metrics: [
        JournalEffectMetric(metric: JournalMetric.hrv, change: -8.2),
        JournalEffectMetric(metric: JournalMetric.restingHr, change: -3),
        JournalEffectMetric(metric: JournalMetric.sleepMins, change: -75),
        JournalEffectMetric(metric: JournalMetric.sleepScore, change: 0.2),
        JournalEffectMetric(metric: JournalMetric.readiness, change: 1),
        JournalEffectMetric(metric: JournalMetric.unknown, change: 9),
      ],
    ),
  ],
  waiting: [JournalWaiting(tag: 'sauna', nights: 3, need: 5)],
);

void main() {
  setUpAll(loadOpenPencilFonts);
  late JournalFixture journal;

  setUp(() async {
    await openMemorySettings();
    journal = JournalFixture()..register();
  });
  tearDown(resetGetx);

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(360, 1200),
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    Get.put(journal.page());
    await tester.pumpWidget(
      GetMaterialApp(
        home: themed(TdMode.light, TdDayState.on, const JournalView()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('each tag reads in plain words, good and bad marked', (
    tester,
  ) async {
    journal
      ..effects = _effects
      ..store('2026-11-20', tags: ['late_caffeine']);
    await pump(tester);

    expect(find.text('12 nights, against 60 others'), findsOneWidget);
    DotKind dot(String line) => tester
        .widget<TdDot>(
          find.descendant(
            of: find.ancestor(of: find.text(line), matching: find.byType(Row)),
            matching: find.byType(TdDot),
          ),
        )
        .kind;
    expect(dot('HRV 8 ms lower'), DotKind.low);
    expect(dot('Resting HR 3 bpm lower'), DotKind.good);
    expect(dot('Sleep 1h 15m less'), DotKind.low);
    expect(dot('Sleep score about the same'), DotKind.fair);
    expect(dot('Recovery 1 point higher'), DotKind.good);
    expect(find.byType(TdDot), findsNWidgets(5));
    expect(find.text(JournalCopy.followNote), findsOneWidget);
    expect(find.text('3 of 5 nights'), findsOneWidget);
  });

  testWidgets('notes are newest first and a tap edits one', (tester) async {
    journal
      ..store('2026-11-20', text: 'Older.')
      ..store('2026-11-27', text: 'Newer.');
    await pump(tester);
    expect(
      tester.getTopLeft(find.text('Newer.')).dy,
      lessThan(tester.getTopLeft(find.text('Older.')).dy),
    );

    await tester.tap(find.text('Older.'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '');
    await tester.pump();
    await tester.tap(find.text(JournalCopy.save));
    await tester.pumpAndSettle();

    expect(journal.stored.keys, ['2026-11-27']);
    expect(find.text('Older.'), findsNothing);
    expect(find.text('Newer.'), findsOneWidget);
  });

  testWidgets('no notes shows one line and a way to add one', (tester) async {
    await pump(tester);
    expect(find.text(JournalCopy.empty), findsOneWidget);

    await tester.tap(find.text(JournalCopy.addNote));
    await tester.pumpAndSettle();
    expect(find.byType(JournalSheet), findsOneWidget);
  });

  testWidgets('a note that is not saved is listed and marked', (tester) async {
    await journal.drafts.keep(
      const JournalDraft(
        note: JournalDay(dayKey: '2026-11-29', text: 'Kept here.'),
        base: JournalDay(dayKey: '2026-11-29'),
      ),
    );
    await pump(tester);

    expect(find.text('Kept here.'), findsOneWidget);
    expect(find.byType(JournalNotSaved), findsOneWidget);
  });

  testWidgets('failed effects leave the notes and read again', (tester) async {
    journal
      ..effectsError = noAnswer
      ..store('2026-11-27', text: 'Still here.');
    await pump(tester);
    expect(find.text('Still here.'), findsOneWidget);
    expect(find.text(JournalCopy.followFailed), findsOneWidget);

    journal
      ..effectsError = null
      ..effects = _effects;
    await tester.tap(find.text(JournalCopy.tryAgain));
    await tester.pumpAndSettle();
    expect(find.text('HRV 8 ms lower'), findsOneWidget);
  });

  testWidgets('a failed page says so and Try again reads it', (tester) async {
    journal.readError = noAnswer;
    await pump(tester);
    expect(find.byType(TdLoadFailed), findsOneWidget);

    journal
      ..readError = null
      ..store('2026-11-27', text: 'Back.');
    await tester.tap(find.text(JournalCopy.tryAgain));
    await tester.pumpAndSettle();
    expect(find.text('Back.'), findsOneWidget);
  });

  testWidgets('fits 320 wide with large text', (tester) async {
    journal
      ..effects = _effects
      ..store(
        '2026-11-27',
        tags: ['x' * 24, 'late_caffeine'],
        text: 'word ' * 90,
      );
    await pump(tester, size: const Size(320, 640), textScale: 1.6);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(JournalView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
