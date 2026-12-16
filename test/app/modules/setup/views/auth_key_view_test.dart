// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/auth_key/controllers/auth_key_controller.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_copy.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_key_block.dart';
import 'package:heliolytics/app/modules/setup/views/auth_key_view.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_link_row.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_sign_in_copy.dart';

import '../../../../support/getx_test_helpers.dart';
import '../../auth_key/auth_key_test_support.dart';

void main() {
  tearDown(resetGetx);

  TdButton saveButton(WidgetTester tester) =>
      tester.widget<TdButton>(find.byType(TdButton));

  testWidgets('empty: asks for the key and disables Save', (tester) async {
    await _pump(tester, AuthKeyFixture.empty().put());

    expect(find.text('HELIO'), findsOneWidget);
    expect(find.text('STEP 1 OF 5'), findsOneWidget);
    expect(find.text('Enter your'), findsOneWidget);
    expect(find.text('strap key'), findsOneWidget);
    expect(find.text(AuthKeyCopy.hint), findsOneWidget);
    expect(find.text('Sign in with Zepp'), findsOneWidget);
    expect(find.text('Found in the Zepp app.'), findsOneWidget);
    expect(find.text(AuthKeyCopy.note), findsOneWidget);
    expect(find.text('Save key'), findsOneWidget);
    expect(find.text('Paste your 32-character key.'), findsOneWidget);
    expect(find.text('Fix the key to save.'), findsNothing);
    expect(_filledDots(tester), 0);
    expect(saveButton(tester).disabled, isTrue);
  });

  testWidgets('a saved key shows and enables Save', (tester) async {
    await _pump(tester, AuthKeyFixture.stored().put());

    expect(find.text('\u2022' * 8), findsNWidgets(4));
    expect(find.text('Paste your 32-character key.'), findsNothing);
    expect(_filledDots(tester), 32);
    expect(saveButton(tester).disabled, isFalse);
  });

  testWidgets('a valid typed key is saved through the setup state', (
    tester,
  ) async {
    final fixture = AuthKeyFixture.empty();
    await _pump(tester, fixture.put());

    await tester.enterText(find.byKey(AuthKeyKeyBlock.inputKey), authKeyValue);
    await tester.pump();
    await tester.tap(find.text('Save key'));
    await tester.pumpAndSettle();

    verify(() => fixture.setup.saveAuthKey(authKeyValue)).called(1);
  });

  testWidgets('a wrong-length key names the problem and saves nothing', (
    tester,
  ) async {
    final fixture = AuthKeyFixture.empty();
    await _pump(tester, fixture.put());

    await tester.enterText(
      find.byKey(AuthKeyKeyBlock.inputKey),
      authKeyShortValue,
    );
    await tester.pump();
    await tester.tap(find.text('Save key'));
    await tester.pumpAndSettle();

    expect(find.text('Needs 32 characters (got 16).'), findsOneWidget);
    expect(find.text('Fix the key to save.'), findsOneWidget);
    expect(find.text('Paste your 32-character key.'), findsNothing);
    expect(_filledDots(tester), 16);
    expect(saveButton(tester).disabled, isTrue);
    verifyNever(() => fixture.setup.saveAuthKey(any()));
  });

  testWidgets('saving: shows the progress label and disables Save', (
    tester,
  ) async {
    await _pump(tester, AuthKeyFixture.empty().put());
    final controller = Get.find<AuthKeyController>();
    controller.setDraft(authKeyValue);
    controller.saveStatus.value = AuthKeySaveStatus.saving;
    await tester.pump();

    expect(find.text(AuthKeyCopy.saving), findsOneWidget);
    expect(find.text('Saving on this device…'), findsOneWidget);
    expect(find.byIcon(TdIcons.loader), findsNWidgets(2));
    expect(saveButton(tester).disabled, isTrue);
  });

  testWidgets('save failed: shows the banner and an enabled Try again', (
    tester,
  ) async {
    final fixture = AuthKeyFixture.saveFailed();
    await _pump(tester, fixture.put());
    final controller = Get.find<AuthKeyController>();
    controller.setDraft(authKeyValue);
    await controller.save();
    await tester.pump();

    expect(find.text('Key not saved'), findsOneWidget);
    expect(find.text('Storage refused it. Try again.'), findsOneWidget);
    expect(find.byIcon(TdIcons.lock), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byIcon(TdIcons.refreshCw), findsOneWidget);
    expect(saveButton(tester).disabled, isFalse);
  });

  group('Zepp link', () {
    TdPill pill(WidgetTester tester) =>
        tester.widget<TdPill>(find.byKey(ZeppLinkRow.pillKey));

    testWidgets('the link row is live when sign in is built', (tester) async {
      await _pump(tester, AuthKeyFixture.zeppReady().put());

      expect(pill(tester).tone, PillTone.ink);
      expect(pill(tester).onTap, isNotNull);
    });

    testWidgets('while sign in is not built the pill is drawn disabled', (
      tester,
    ) async {
      await _pump(tester, AuthKeyFixture.empty().put());

      expect(pill(tester).tone, PillTone.well);
      expect(pill(tester).onTap, isNull);
    });

    testWidgets('a key from Zepp fills the field and says so', (tester) async {
      final fixture = AuthKeyFixture.empty();
      final controller = fixture.put();
      await _pump(tester, controller);

      controller.fillFromZepp(authKeyValue);
      await tester.pump();

      expect(find.text(ZeppSignInCopy.filledNote), findsOneWidget);
      expect(find.text(AuthKeyCopy.note), findsNothing);
      expect(find.text('Fetched from Zepp'), findsOneWidget);
      expect(saveButton(tester).disabled, isFalse);
      verifyNever(() => fixture.setup.saveAuthKey(any()));
    });
  });
}

Future<void> _pump(WidgetTester tester, AuthKeyController controller) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
  await controller.load();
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

/// The dots of the fill meter that are drawn in the accent colour.
int _filledDots(WidgetTester tester) {
  final ac = tester.element(find.byType(AuthKeyView)).td.ac;
  return tester
      .widgetList<Container>(find.byType(Container))
      .where((box) {
        final decoration = box.decoration;
        return decoration is BoxDecoration &&
            box.constraints?.maxWidth == 14 &&
            decoration.color == ac;
      })
      .length;
}
