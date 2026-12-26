// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/journal/views/journal_copy.dart';
import 'package:heliolytics/modules/journal/views/journal_parts.dart';
import 'package:heliolytics/modules/journal/views/journal_sheet.dart';
import 'package:heliolytics/modules/journal/views/journal_today_row.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../../../support/memory_settings.dart';
import '../journal_test_support.dart';

const _older = '2026-11-28';

void main() {
  setUpAll(loadOpenPencilFonts);
  late JournalFixture journal;

  setUp(() async {
    await openMemorySettings();
    journal = JournalFixture()..register();
  });
  tearDown(resetGetx);

  /// The Today row for the older day; a tap opens the sheet.
  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 760),
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final row = Get.put(journal.row(_older.obs));
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/',
        getPages: [
          GetPage<void>(
            name: '/',
            page: () => themed(
              TdMode.light,
              TdDayState.on,
              Scaffold(body: JournalTodayRow(controller: row)),
            ),
          ),
          GetPage<void>(
            name: Routes.journal,
            page: () => const Text('journal page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(JournalTodayRow));
    await tester.pumpAndSettle();
  }

  Finder text() => find.byType(TextField).last;

  Future<void> tapSave(WidgetTester tester) async {
    await tester.tap(find.text(JournalCopy.save));
    await tester.pumpAndSettle();
  }

  testWidgets('a saved note closes the sheet and shows on the row', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Late meal'));
    await tester.enterText(text(), 'Dinner at ten.');
    await tester.pump();
    await tapSave(tester);

    expect(find.byType(JournalSheet), findsNothing);
    expect(journal.stored[_older]?.tags, ['late_meal']);
    expect(find.text('Late meal'), findsOneWidget);
    expect(find.byType(JournalNotSaved), findsNothing);
  });

  testWidgets('a failed save keeps the sheet and the text, and says so', (
    tester,
  ) async {
    journal.saveError = noAnswer;
    await open(tester);
    await tester.enterText(text(), 'Dinner at ten.');
    await tester.pump();
    await tapSave(tester);

    expect(find.widgetWithText(TextField, 'Dinner at ten.'), findsOneWidget);
    expect(find.textContaining('Not saved. The note is kept'), findsOneWidget);

    // It is on the phone now, so leaving loses nothing and asks nothing.
    await tester.tap(find.byIcon(TdIcons.x));
    await tester.pumpAndSettle();
    expect(find.byType(JournalSheet), findsNothing);
    expect(find.byType(JournalNotSaved), findsOneWidget);
  });

  testWidgets('offline says the note is not on the server', (tester) async {
    journal.offline = true;
    await open(tester);
    await tester.tap(find.text('Ill'));
    await tester.pump();
    await tapSave(tester);

    expect(find.text(JournalCopy.offline), findsOneWidget);
    expect(journal.sent, isEmpty);
  });

  testWidgets('Back with typed text asks first', (tester) async {
    await open(tester);
    await tester.enterText(text(), 'Dinner at ten.');
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(TdDiscardScope.title), findsOneWidget);
    await tester.tap(find.text(TdDiscardScope.keep));
    await tester.pumpAndSettle();
    expect(find.text('Dinner at ten.'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.text(TdDiscardScope.discard));
    await tester.pumpAndSettle();
    expect(find.byType(JournalSheet), findsNothing);
    expect(journal.drafts.drafts, isEmpty);
  });

  testWidgets('Back waits for a running save', (tester) async {
    journal.saving = Completer<void>();
    await open(tester);
    await tester.tap(find.text('Ill'));
    await tester.pump();
    await tester.tap(find.text(JournalCopy.save));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(JournalSheet), findsOneWidget);
    expect(find.text(TdDiscardScope.title), findsNothing);

    journal.saving!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(JournalSheet), findsNothing);
  });

  testWidgets('nothing can be typed into a note on its way', (tester) async {
    journal.saving = Completer<void>();
    await open(tester);
    await tester.tap(text());
    await tester.enterText(text(), 'Dinner at ten.');
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.text(JournalCopy.save));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isFalse);

    journal
      ..saveError = noAnswer
      ..saving!.complete();
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('All notes keeps the typed text and opens the page', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(text(), 'Dinner at ten.');
    await tester.pump();
    await tester.tap(find.text(JournalCopy.allNotes));
    await tester.pumpAndSettle();

    expect(find.text('journal page'), findsOneWidget);
    expect(journal.drafts.drafts[_older]?.note.text, 'Dinner at ten.');
  });

  testWidgets('typed text outlives an app the system ends', (tester) async {
    await open(tester);
    await tester.enterText(text(), 'Dinner at ten.');
    await tester.pump();
    for (final state in ['inactive', 'hidden']) {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.lifecycle.name,
        SystemChannels.lifecycle.codec.encodeMessage(
          'AppLifecycleState.$state',
        ),
        (_) {},
      );
    }
    await tester.pump();

    expect(journal.drafts.drafts[_older]?.note.text, 'Dinner at ten.');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('an own tag is added and an odd one is refused', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField).first, 'Tea!');
    await tester.pump();
    await tester.tap(find.byIcon(TdIcons.plus));
    await tester.pump();
    expect(find.text(JournalCopy.tagRule), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Green tea');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.widgetWithText(JournalTagChip, 'Green tea'), findsOneWidget);
    expect(find.text(JournalCopy.tagRule), findsNothing);
  });

  for (final width in [320.0, 412.0]) {
    testWidgets('fits $width wide with large text and the keyboard', (
      tester,
    ) async {
      journal
        ..ownTags = ['x' * 24, 'sauna', 'cold shower']
        ..store(_older, tags: ['alcohol', 'x' * 24], text: 'word ' * 120)
        ..saveError = noAnswer;
      await open(tester, size: Size(width, 640), textScale: 1.6);
      expect(tester.takeException(), isNull);
      expect(find.text(JournalCopy.textCount(599)), findsOneWidget);

      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.enterText(text(), 'Short.');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tapSave(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
