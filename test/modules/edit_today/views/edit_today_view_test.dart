// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/day_bundle.dart';
import 'package:heliolytics/data/models/today_layout.dart';
import 'package:heliolytics/modules/edit_today/bindings/edit_today_binding.dart';
import 'package:heliolytics/modules/edit_today/controllers/edit_today_controller.dart';
import 'package:heliolytics/modules/edit_today/views/edit_today_copy.dart';
import 'package:heliolytics/modules/today/views/today_copy.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../../../support/haptics_support.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import '../edit_today_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  EditTodayScreen screen, {
  VoidCallback? onClose,
  bool withMaterial = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  addTearDown(() {
    Get.delete<EditTodayController>(force: true);
    Get.delete<TodayController>(tag: EditTodayBinding.todayTag, force: true);
  });
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: (withMaterial ? themed : themeWithoutMaterial)(
          TdMode.light,
          TdDayState.on,
          screen.view(onClose: onClose),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    registerFallbackValue(const DayBundle());
  });
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('edit mode draws the sheet and Cancel closes it', (tester) async {
    final screen = EditTodayScreen(
      layout: const TodayLayout(pinned: [TodayCardId.sleep]),
    );
    await _pump(tester, screen);

    expect(find.text(EditTodayCopy.sheetTitle), findsOneWidget);
    expect(find.text(EditTodayCopy.pinnedCount(1)), findsOneWidget);
    expect(find.text(EditTodayCopy.topCard), findsOneWidget);
    expect(find.text(EditTodayCopy.alwaysFirst), findsOneWidget);
    expect(find.text(EditTodayCopy.rest), findsOneWidget);

    await tester.tap(find.text(EditTodayCopy.cancel));
    await tester.pumpAndSettle();

    expect(screen.controller.sheetOpen.value, isFalse);
    expect(find.text(EditTodayCopy.sheetTitle), findsNothing);
  });

  testWidgets('Done saves the draft and raises the saved toast', (
    tester,
  ) async {
    final screen = EditTodayScreen(
      layout: const TodayLayout(pinned: [TodayCardId.sleep]),
    );
    await _pump(tester, screen);

    await tester.tap(find.text(EditTodayCopy.done));
    await tester.pumpAndSettle();

    expect(screen.controller.sheetOpen.value, isFalse);
    expect(screen.controller.savedToast.value, isTrue);
    expect(find.text(EditTodayCopy.todaySaved), findsOneWidget);
  });

  testWidgets('the page brings its own Material, as the route has none', (
    tester,
  ) async {
    final screen = EditTodayScreen();
    await _pump(tester, screen, withMaterial: false);

    expect(
      find.ancestor(
        of: find.byType(TodayView),
        matching: find.byType(Material),
      ),
      findsWidgets,
    );
    expect(
      DefaultTextStyle.of(
        tester.element(find.text(EditTodayCopy.sheetTitle)),
      ).style.decoration,
      isNot(TextDecoration.underline),
    );
  });

  testWidgets('a past day opens the Today page of that day', (tester) async {
    const past = '2026-11-27';
    final screen = EditTodayScreen(dayKey: past);
    await _pump(tester, screen);

    final today = Get.find<TodayController>(tag: EditTodayBinding.todayTag);
    expect(today.selectedDayKey.value, past);
    expect(today.isTodaySelected, isFalse);
  });

  testWidgets('Done returns to the Today page once the layout is saved', (
    tester,
  ) async {
    var closed = 0;
    final screen = EditTodayScreen();
    await _pump(tester, screen, onClose: () => closed++);
    await tester.tap(find.text(EditTodayCopy.pin).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text(EditTodayCopy.done));
    await tester.pumpAndSettle();

    expect(closed, 1);
    expect(screen.storage.pinned, isNotEmpty);
  });

  testWidgets('Cancel returns to the Today page and keeps the layout', (
    tester,
  ) async {
    var closed = 0;
    final screen = EditTodayScreen();
    await _pump(tester, screen, onClose: () => closed++);
    await tester.tap(find.text(EditTodayCopy.pin).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text(EditTodayCopy.cancel));
    await tester.pumpAndSettle();

    expect(closed, 1);
    expect(screen.storage.pinned, isEmpty);
  });

  testWidgets('a failed save stays on the sheet and Retry then returns', (
    tester,
  ) async {
    var closed = 0;
    final flaky = FlakyLayoutStorage()..failing = true;
    final screen = EditTodayScreen(editStorage: flaky);
    await _pump(tester, screen, onClose: () => closed++);
    await tester.tap(find.text(EditTodayCopy.pin).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text(EditTodayCopy.done));
    await tester.pumpAndSettle();

    expect(closed, 0);
    expect(screen.controller.pageState, EditTodayPageState.saveFailed);
    expect(find.text(EditTodayCopy.retry), findsOneWidget);

    flaky.failing = false;
    await tester.tap(find.text(EditTodayCopy.retry));
    await tester.pumpAndSettle();

    expect(closed, 1);
    expect(flaky.pinned, isNotEmpty);
  });

  testWidgets('a Pin chip pins the card into the pinned list', (tester) async {
    final screen = EditTodayScreen();
    await _pump(tester, screen);

    await tester.tap(find.text(EditTodayCopy.pin).first);
    await tester.pumpAndSettle();

    expect(screen.controller.draft.value.pinned, isNotEmpty);
  });

  testWidgets('all hidden offers Show cards and reopens the sheet', (
    tester,
  ) async {
    final screen = EditTodayScreen(
      layout: TodayLayout(hidden: TodayCardId.values.toList()),
    );
    await _pump(tester, screen);

    expect(find.text(TodayCopy.allHidden), findsOneWidget);
    expect(find.text(TodayCopy.onlyRecoveryShows), findsOneWidget);

    await tester.tap(find.text(TodayCopy.showCards));
    await tester.pumpAndSettle();

    expect(screen.controller.sheetOpen.value, isTrue);
    expect(find.text(EditTodayCopy.sheetTitle), findsOneWidget);
  });

  testWidgets('long-pressing a card row opens the hold menu', (tester) async {
    final screen = EditTodayScreen(
      layout: const TodayLayout(pinned: [TodayCardId.sleep]),
    );
    await _pump(tester, screen);

    await tester.longPress(
      find.text(EditTodayCopy.cardLabel(TodayCardId.load)),
    );
    await tester.pumpAndSettle();

    expect(screen.controller.pageState, EditTodayPageState.longPressMenu);
    expect(find.text(EditTodayCopy.menuPin), findsOneWidget);
    expect(find.text(EditTodayCopy.menuHide), findsOneWidget);
    expect(find.text(EditTodayCopy.menuEdit), findsOneWidget);

    await tester.tapAt(const Offset(10, 700));
    await tester.pumpAndSettle();

    expect(screen.controller.pageState, EditTodayPageState.editMode);
    expect(find.text(EditTodayCopy.sheetTitle), findsOneWidget);
  });

  for (final (row, id) in [
    ('pinned', TodayCardId.sleep),
    ('rest', TodayCardId.load),
  ]) {
    testWidgets('holding a $row row is felt once', (tester) async {
      final felt = recordHaptics();
      final screen = EditTodayScreen(
        layout: const TodayLayout(pinned: [TodayCardId.sleep]),
      );
      await _pump(tester, screen);

      await tester.longPress(find.text(EditTodayCopy.cardLabel(id)).last);
      await tester.pumpAndSettle();

      expect(screen.controller.menuCard.value, id);
      expect(felt, [longPressTick]);
    });
  }

  testWidgets('the hold menu Pin pins the card and saves the layout', (
    tester,
  ) async {
    final screen = EditTodayScreen(
      layout: const TodayLayout(pinned: [TodayCardId.sleep]),
    );
    await _pump(tester, screen);

    await tester.longPress(
      find.text(EditTodayCopy.cardLabel(TodayCardId.load)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(EditTodayCopy.menuPin));
    await tester.pumpAndSettle();

    expect(screen.controller.draft.value.pinned, [
      TodayCardId.sleep,
      TodayCardId.load,
    ]);
    expect(screen.storage.layout.pinned, [TodayCardId.sleep, TodayCardId.load]);
    expect(screen.controller.pageState, EditTodayPageState.savedToast);
  });

  testWidgets('the hold menu Hide hides the card and saves the layout', (
    tester,
  ) async {
    final screen = EditTodayScreen(
      layout: const TodayLayout(pinned: [TodayCardId.sleep]),
    );
    await _pump(tester, screen);

    await tester.longPress(
      find.text(EditTodayCopy.cardLabel(TodayCardId.stress)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(EditTodayCopy.menuHide));
    await tester.pumpAndSettle();

    expect(screen.controller.draft.value.hidden, contains(TodayCardId.stress));
    expect(screen.storage.layout.hidden, contains(TodayCardId.stress));
    expect(screen.controller.pageState, EditTodayPageState.savedToast);
  });

  testWidgets('the hold menu hides a card', (tester) async {
    final screen = EditTodayScreen(
      layout: const TodayLayout(pinned: [TodayCardId.sleep]),
      setup: (controller) => controller.openMenu(TodayCardId.load),
    );
    await _pump(tester, screen);

    expect(find.text(EditTodayCopy.menuPin), findsOneWidget);
    expect(find.text(EditTodayCopy.menuHide), findsOneWidget);
    expect(find.text(EditTodayCopy.menuEdit), findsOneWidget);

    await tester.tap(find.text(EditTodayCopy.menuHide));
    await tester.pumpAndSettle();

    expect(screen.controller.draft.value.hidden, contains(TodayCardId.load));
    expect(screen.controller.menuCard.value, isNull);
  });

  testWidgets('a refused menu pin reopens the sheet with the toast', (
    tester,
  ) async {
    late EditTodayController controller;
    final screen = EditTodayScreen(
      setup: (value) {
        controller = value;
        controller.pin(TodayCardId.sleep);
        controller.pin(TodayCardId.body);
        controller.openMenu(TodayCardId.load);
      },
    );
    await _pump(tester, screen);

    await tester.tap(find.text(EditTodayCopy.menuPin));
    await tester.pumpAndSettle();

    expect(controller.pageState, EditTodayPageState.thirdPinRefused);
    expect(controller.sheetOpen.value, isTrue);
    expect(find.text(EditTodayCopy.twoPinned), findsOneWidget);
  });

  testWidgets('only pinned rows draw a grip', (tester) async {
    final screen = EditTodayScreen(
      layout: const TodayLayout(
        pinned: [TodayCardId.sleep, TodayCardId.load],
      ),
    );
    await _pump(tester, screen);

    expect(find.byIcon(TdIcons.gripVertical), findsNWidgets(2));
  });
}
