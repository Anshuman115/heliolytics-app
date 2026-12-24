// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/modules/setup/controllers/setup_controller.dart';
import 'package:heliolytics/modules/setup/views/about_you_view.dart';

import '../../../support/getx_test_helpers.dart';
import '../support/setup_test_services.dart';

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));
  tearDown(resetGetx);

  testWidgets('empty: shows the optional profile with placeholder hints', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    await _pump(tester, services.create());

    expect(find.text('HELIO'), findsOneWidget);
    expect(find.text('STEP 2 OF 7'), findsOneWidget);
    expect(find.text('Tell us'), findsOneWidget);
    expect(find.text('about you'), findsOneWidget);
    expect(find.text('Optional · sharpens your load'), findsOneWidget);
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('Jane Doe'), findsOneWidget);
    expect(find.text('Birth date'), findsOneWidget);
    expect(find.text('YYYY-MM-DD'), findsOneWidget);
    expect(find.text('Sex for load'), findsOneWidget);
    expect(find.text('Not set'), findsOneWidget);
    expect(find.text('Male'), findsOneWidget);
    expect(find.text('Female'), findsOneWidget);
    expect(find.text('Height cm'), findsOneWidget);
    expect(find.text('170'), findsOneWidget);
    expect(find.text('Weight kg'), findsOneWidget);
    expect(find.text('65'), findsOneWidget);
    expect(find.text('you can skip this'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('Enter a valid date.'), findsNothing);
    expect(find.text('Height must be 50–250 cm.'), findsNothing);
    expect(find.text('Fix the errors to continue.'), findsNothing);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  testWidgets('filled: loads the saved profile into the fields', (
    tester,
  ) async {
    final services = SetupTestServices()
      ..profile = UserProfile(
        name: 'Anshu Tripathy',
        birthDate: DateTime.utc(1991, 6, 14),
        sex: UserProfile.male,
        heightCm: 178,
        weightKg: 72,
      );
    addTearDown(services.dispose);
    await _pump(tester, services.create());

    expect(find.text('Anshu Tripathy'), findsOneWidget);
    expect(find.text('1991-06-14'), findsOneWidget);
    expect(find.text('178'), findsOneWidget);
    expect(find.text('72'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  testWidgets('error: shows both field messages and a disabled Continue', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.create();
    controller.setName('Anshu Tripathy');
    controller.setBirthDate('1991-13-40');
    controller.setSex(UserProfile.male);
    controller.setHeight('400');
    controller.setWeight('72');
    await controller.continueAboutYou();
    await _pump(tester, controller, state: TdDayState.off);

    expect(find.text('Anshu Tripathy'), findsOneWidget);
    expect(find.text('1991-13-40'), findsOneWidget);
    expect(find.text('400'), findsOneWidget);
    expect(find.text('72'), findsOneWidget);
    expect(find.text('Enter a valid date.'), findsOneWidget);
    expect(find.text('Height must be 50–250 cm.'), findsOneWidget);
    expect(find.text('Fix the errors to continue.'), findsOneWidget);
    expect(find.byIcon(TdIcons.alertCircle), findsNWidgets(2));
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('error: a long name and a heavy weight show both lines', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.create();
    controller.setName('a' * 120);
    controller.setBirthDate('1991-04-12');
    controller.setSex(UserProfile.male);
    controller.setHeight('178');
    controller.setWeight('400');
    await controller.continueAboutYou();
    await _pump(tester, controller, state: TdDayState.off);

    expect(find.text('Keep under 100 characters.'), findsOneWidget);
    expect(find.text('Weight must be 20–300 kg.'), findsOneWidget);
    expect(find.text('Enter a valid date.'), findsNothing);
    expect(find.text('Height must be 50–250 cm.'), findsNothing);
    expect(find.byIcon(TdIcons.alertCircle), findsNWidgets(2));
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('meets the Android tap target guideline', (tester) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final handle = tester.ensureSemantics();
    await _pump(tester, services.create());

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    handle.dispose();
  });

  testWidgets('error: a control character in the name shows its message', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.create();
    controller.setName('Anshu\u0001Tripathy');
    controller.setBirthDate('1991-04-12');
    await controller.continueAboutYou();
    await _pump(tester, controller, state: TdDayState.off);

    expect(find.text('Remove control characters.'), findsOneWidget);
    expect(find.text('Keep under 100 characters.'), findsNothing);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  for (final label in ['Name', 'Height cm', 'Weight kg']) {
    testWidgets('tapping the $label label focuses its field', (tester) async {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      await _pump(tester, services.create());

      final field = find
          .ancestor(
            of: find.text(label),
            matching: find.byType(GestureDetector),
          )
          .first;
      final input = find.descendant(
        of: field,
        matching: find.byType(TextField),
      );
      expect(
        tester.widget<TextField>(input).focusNode!.hasFocus,
        isFalse,
      );

      await tester.tap(find.text(label));
      await tester.pump();

      expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);
    });
  }

  testWidgets('a profile the phone cannot store says so', (tester) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    when(
      () => services.setup.saveProfile(any()),
    ).thenThrow(StateError('full'));
    await _pump(tester, services.create());

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(
      find.text('This phone could not save it. Tap Continue again.'),
      findsOneWidget,
    );
  });
}

Future<void> _pump(
  WidgetTester tester,
  SetupController controller, {
  TdDayState state = TdDayState.on,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
  Get.put(controller);
  unawaited(controller.load());
  await tester.pumpWidget(
    MaterialApp(
      theme: tdTheme(TdMode.light, state),
      home: const AboutYouView(),
    ),
  );
  await tester.pumpAndSettle();
}
