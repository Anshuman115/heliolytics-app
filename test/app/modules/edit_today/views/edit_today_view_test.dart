// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/today_layout.dart';
import 'package:heliolytics/app/modules/edit_today/bindings/edit_today_binding.dart';
import 'package:heliolytics/app/modules/edit_today/controllers/edit_today_controller.dart';
import 'package:heliolytics/app/modules/edit_today/views/edit_today_copy.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../edit_today_test_support.dart';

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

Future<void> _pump(WidgetTester tester, EditTodayScreen screen) async {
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
        child: themed(TdMode.light, TdDayState.on, screen.view()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    registerFallbackValue(const DayBundle());
  });
  setUpAll(_loadAppFonts);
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

  testWidgets('a Pin chip pins the card into the pinned list', (
    tester,
  ) async {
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

    expect(find.text(EditTodayCopy.allHidden), findsOneWidget);
    expect(find.text(EditTodayCopy.onlyRecoveryShows), findsOneWidget);

    await tester.tap(find.text(EditTodayCopy.showCards));
    await tester.pumpAndSettle();

    expect(screen.controller.sheetOpen.value, isTrue);
    expect(find.text(EditTodayCopy.sheetTitle), findsOneWidget);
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
}
