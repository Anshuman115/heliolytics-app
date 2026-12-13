// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/modules/setup/controllers/setup_controller.dart';
import 'package:heliolytics/app/modules/setup/views/about_you_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../support/setup_test_services.dart';

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));
  tearDown(resetGetx);

  testWidgets('tapping Birth date opens the picker and writes the pick', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.create();
    await _pump(tester, controller);

    await tester.tap(find.text('YYYY-MM-DD'));
    await tester.pumpAndSettle();

    final dialog = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(dialog.initialDate, DateTime(1990));
    expect(dialog.firstDate, DateTime(1900));
    final today = dayKeyToDate(todayDayKey());
    expect(dialog.lastDate, DateTime(today.year, today.month, today.day));

    await tester.tap(find.text('15'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.byType(DatePickerDialog), findsNothing);
    expect(find.text('1990-01-15'), findsOneWidget);
    expect(controller.birthDate.value, '1990-01-15');
  });

  testWidgets(
    'the picker opens on the saved date and the field has no keyboard',
    (tester) async {
      final services = SetupTestServices()
        ..profile = UserProfile(birthDate: DateTime.utc(1991, 6, 14));
      addTearDown(services.dispose);
      await _pump(tester, services.create());

      final birth = find.ancestor(
        of: find.text('1991-06-14'),
        matching: find.byType(TextField),
      );
      expect(tester.widget<TextField>(birth).readOnly, isTrue);

      await tester.tap(find.text('1991-06-14'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DatePickerDialog>(find.byType(DatePickerDialog))
            .initialDate,
        DateTime(1991, 6, 14),
      );

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('1991-06-14'), findsOneWidget);
    },
  );

  testWidgets('a bad saved date still shows the error and opens the picker', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.create();
    controller.setBirthDate('1991-13-40');
    await controller.continueAboutYou();
    await _pump(tester, controller);

    expect(find.text('Enter a valid date.'), findsOneWidget);
    await tester.tap(find.text('1991-13-40'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<DatePickerDialog>(find.byType(DatePickerDialog))
          .initialDate,
      DateTime(1990),
    );
  });
}

Future<void> _pump(WidgetTester tester, SetupController controller) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
  Get.put(controller);
  unawaited(controller.load());
  await tester.pumpWidget(
    MaterialApp(
      theme: tdTheme(TdMode.light, TdDayState.on),
      home: const AboutYouView(),
    ),
  );
  await tester.pumpAndSettle();
}
