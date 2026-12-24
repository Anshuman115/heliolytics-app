// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_toggle.dart';
import 'package:heliolytics/data/models/wind_down_pattern.dart';
import 'package:heliolytics/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/modules/sleep_plan/controllers/wind_down_reminder_controller.dart';
import 'package:heliolytics/modules/sleep_plan/views/wind_down_copy.dart';
import 'package:heliolytics/modules/sleep_plan/views/wind_down_reminder_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import 'wind_down_test_support.dart';

Future<void> _pump(WidgetTester tester, Widget view) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themeWithoutMaterial(TdMode.light, TdDayState.on, view),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets(
    'the pattern row draws Two short and opens the strap pattern sheet',
    (tester) async {
      final fixture = WindDownFixture.on();
      final controller = fixture.put();

      await _pump(tester, const WindDownReminderView());

      expect(find.text('Two short'), findsOneWidget);

      await tester.tap(find.text('Pattern'));
      await tester.pumpAndSettle();

      expect(controller.pageState, WindDownPageState.patternChosen);
      expect(find.text('STRAP PATTERN'), findsOneWidget);
      expect(
        DefaultTextStyle.of(
          tester.element(find.text('STRAP PATTERN')),
        ).style.decoration,
        anyOf(isNull, TextDecoration.none),
      );
      expect(find.text('One short'), findsOneWidget);
      expect(find.text('Three short'), findsOneWidget);
      expect(find.text('One long'), findsOneWidget);
      expect(find.text('Two short'), findsNWidgets(2));
    },
  );

  testWidgets('choosing a pattern and saving keeps it on the row', (
    tester,
  ) async {
    final fixture = WindDownFixture.on();
    final controller = fixture.put();

    await _pump(tester, const WindDownReminderView());
    await tester.tap(find.text('Pattern'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('One long'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(controller.patternSheetOpen.value, isFalse);
    expect(controller.pattern.value, WindDownPattern.oneLong);
    expect(
      fixture.store.getString(WindDownReminderStorage.patternKey),
      WindDownPattern.oneLong.wireName,
    );
    expect(find.text('STRAP PATTERN'), findsNothing);
    expect(find.text('One long'), findsOneWidget);
  });

  testWidgets('a buzz toggle moves at once', (tester) async {
    WindDownFixture.on().put();
    await _pump(tester, const WindDownReminderView());
    bool phone() =>
        tester.widget<TdToggle>(find.byType(TdToggle).first).value;
    final before = phone();

    await tester.tap(find.byType(TdToggle).first);
    await tester.pumpAndSettle();

    expect(phone(), !before);
  });

  testWidgets('a lead time that did not save says so and offers Retry', (
    tester,
  ) async {
    final fixture = WindDownFixture.on();
    final controller = fixture.put();
    await _pump(tester, const WindDownReminderView());

    await controller.setLeadMin(15);
    await tester.pumpAndSettle();

    expect(find.text(WindDownCopy.leadNotSaved), findsOneWidget);
    expect(find.text(WindDownCopy.retry), findsOneWidget);
  });
}
