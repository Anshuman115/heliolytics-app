// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/modules/setup/controllers/setup_controller.dart';
import 'package:heliolytics/app/modules/setup/views/auth_key_view.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_link_row.dart';

import '../../../../support/getx_test_helpers.dart';
import '../support/setup_test_services.dart';

const _validKey = '4A9F22B1C0D38E7F5A162C9B44DE10F2';
const _wrongLengthKey = '4A9F22B1C0D38E7F5A162C9B44DE';
const _notHexKey = '4A9F22B1C0D38E7F5A162C9B44DEG7Z9';
const _validFormatted = '4A9F 22B1 C0D3 8E7F\n5A16 2C9B 44DE 10F2';

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));
  tearDown(resetGetx);

  testWidgets('empty: asks for the key and disables Save', (tester) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    await _pump(tester, services.create());

    expect(find.text('HELIO'), findsOneWidget);
    expect(find.text('STEP 1 OF 5'), findsOneWidget);
    expect(find.text('Enter your'), findsOneWidget);
    expect(find.text('strap key'), findsOneWidget);
    expect(find.text('Found in the Zepp app.'), findsOneWidget);
    expect(find.text('AUTH KEY'), findsOneWidget);
    expect(find.text('32 hex characters'), findsOneWidget);
    expect(find.text('Sign in with Zepp'), findsOneWidget);
    expect(find.text('stored on this device'), findsOneWidget);
    expect(find.text('Save key'), findsOneWidget);
    expect(find.text('Paste your 32-character key.'), findsOneWidget);
    expect(find.text('Fix the key to save.'), findsNothing);
    expect(find.byIcon(TdIcons.eye), findsOneWidget);
    expect(find.byIcon(TdIcons.eyeOff), findsNothing);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('a saved key fills the field and enables Save', (tester) async {
    final services = SetupTestServices()..savedAuthKey = _validKey;
    addTearDown(services.dispose);
    await _pump(tester, services.create());
    await tester.pumpAndSettle();

    expect(_keyText(tester), _validFormatted);
    expect(find.text('Paste your 32-character key.'), findsNothing);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  testWidgets('wrong length: counts the typed characters and disables Save', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.create();
    controller.setAuthKey(_wrongLengthKey);
    await controller.saveAuthKey();
    await _pump(tester, controller);

    expect(find.text('Needs 32 · you have 28.'), findsOneWidget);
    expect(find.text('Fix the key to save.'), findsOneWidget);
    expect(find.text('Save key'), findsOneWidget);
    expect(find.text('Paste your 32-character key.'), findsNothing);
    expect(find.byIcon(TdIcons.alertCircle), findsOneWidget);
    expect(find.byIcon(TdIcons.eyeOff), findsOneWidget);
    expect(_keyText(tester), '4A9F 22B1 C0D3 8E7F\n5A16 2C9B 44DE');
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('not hex: names the character set and disables Save', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.create();
    controller.setAuthKey(_notHexKey);
    await controller.saveAuthKey();
    await _pump(tester, controller);

    expect(find.text('Only hex 0-9 and a-f.'), findsOneWidget);
    expect(find.text('Fix the key to save.'), findsOneWidget);
    expect(find.text('Needs 32 · you have 32.'), findsNothing);
    expect(find.byIcon(TdIcons.alertCircle), findsOneWidget);
    expect(find.byIcon(TdIcons.eyeOff), findsOneWidget);
    expect(_keyText(tester), '4A9F 22B1 C0D3 8E7F\n5A16 2C9B 44DE G7Z9');
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('saving: shows the local save status and disables Save', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.create();
    controller.setAuthKey(_validKey);
    controller.authKeySaving.value = true;
    await _pump(tester, controller);

    expect(find.text('Saving on this device…'), findsOneWidget);
    expect(find.text('Saving…'), findsOneWidget);
    expect(find.text('Paste your 32-character key.'), findsNothing);
    expect(find.text('Fix the key to save.'), findsNothing);
    expect(_keyText(tester), _validFormatted);
    expect(find.byIcon(TdIcons.loader), findsNWidgets(2));
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('save failed: shows the banner and an enabled Try again', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.create();
    controller.setAuthKey(_validKey);
    controller.authKeySaveFailed.value = true;
    await _pump(tester, controller);

    expect(find.text('Key not saved'), findsOneWidget);
    expect(find.text('Storage refused it. Try again.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Paste your 32-character key.'), findsNothing);
    expect(find.text('Fix the key to save.'), findsNothing);
    expect(_keyText(tester), _validFormatted);
    expect(find.byIcon(TdIcons.lock), findsOneWidget);
    expect(find.byIcon(TdIcons.refreshCw), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  group('Zepp link', () {
    TdPill pill(WidgetTester tester) =>
        tester.widget<TdPill>(find.byKey(ZeppLinkRow.pillKey));

    testWidgets('06: the link row sits under the key card', (tester) async {
      final services = SetupTestServices()..zeppAvailable = true;
      addTearDown(services.dispose);
      await _pump(tester, services.create());

      expect(find.text('Paste a key, or'), findsOneWidget);
      expect(find.text('Sign in with Zepp'), findsOneWidget);
      expect(find.text('stored on this device'), findsOneWidget);
      expect(pill(tester).tone, PillTone.ink);
      expect(pill(tester).onTap, isNotNull);
    });

    testWidgets('while sign in is not built the pill is drawn disabled', (
      tester,
    ) async {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      await _pump(tester, services.create());

      expect(pill(tester).tone, PillTone.well);
      expect(pill(tester).onTap, isNull);
    });

    testWidgets('a key from Zepp fills the field, enables Save key and says so', (
      tester,
    ) async {
      final services = SetupTestServices()..zeppAvailable = true;
      addTearDown(services.dispose);
      final controller = services.create();
      await _pump(tester, controller);

      controller.fillAuthKeyFromZepp('4a9f22b1c0d38e7f5a162c9b44de10f2');
      await tester.pump();

      expect(_keyText(tester), '4a9f 22b1 c0d3 8e7f\n5a16 2c9b 44de 10f2');
      expect(find.text('filled in for you'), findsOneWidget);
      expect(find.text('stored on this device'), findsNothing);
      expect(find.text('Fetched from Zepp'), findsOneWidget);
      expect(find.text('Sign in again'), findsOneWidget);
      expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
    });

    testWidgets('Save key after Zepp stores the key', (tester) async {
      final services = SetupTestServices()..zeppAvailable = true;
      addTearDown(services.dispose);
      final controller = services.create();
      await _pump(tester, controller);
      controller.fillAuthKeyFromZepp('4a9f22b1c0d38e7f5a162c9b44de10f2');
      await tester.pump();

      await tester.tap(find.text('Save key'));
      await tester.pumpAndSettle();

      verify(
        () => services.setup.saveAuthKey('4a9f22b1c0d38e7f5a162c9b44de10f2'),
      ).called(1);
    });

    testWidgets('a second tap on Save key while it runs stores nothing more', (
      tester,
    ) async {
      final services = SetupTestServices()..zeppAvailable = true;
      addTearDown(services.dispose);
      when(
        () => services.setup.saveAuthKey(any()),
      ).thenAnswer((_) => Completer<void>().future);
      final controller = services.create();
      await _pump(tester, controller);
      controller.fillAuthKeyFromZepp('4a9f22b1c0d38e7f5a162c9b44de10f2');
      await tester.pump();

      await tester.tap(find.text('Save key'));
      await tester.pump();
      await tester.tap(find.text('Saving…'));
      await tester.pump();

      verify(() => services.setup.saveAuthKey(any())).called(1);
    });
  });
}

Future<void> _pump(WidgetTester tester, SetupController controller) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
  Get.put(controller);
  await tester.pumpWidget(
    MaterialApp(
      theme: tdTheme(TdMode.light, TdDayState.on),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: const AuthKeyView(),
    ),
  );
  await tester.pumpAndSettle();
}

String _keyText(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).controller.text;
