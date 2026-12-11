// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/auth_key/controllers/auth_key_controller.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_copy.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_key_block.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_settings_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../auth_key_test_support.dart';

Future<AuthKeyController> _pump(
  WidgetTester tester,
  AuthKeyFixture fixture,
) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(TdMode.light, TdDayState.on, const AuthKeySettingsView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

bool _saveDisabled(WidgetTester tester) =>
    tester.widget<TdButton>(find.byType(TdButton)).disabled;

void main() {
  setUpAll(() => registerFallbackValue(''));
  tearDown(resetGetx);

  testWidgets('an empty screen offers the field and a disabled Save', (
    tester,
  ) async {
    await _pump(tester, AuthKeyFixture.empty());

    expect(find.text(AuthKeyCopy.title), findsOneWidget);
    expect(find.text(AuthKeyCopy.caption), findsOneWidget);
    expect(find.text(AuthKeyCopy.hint), findsOneWidget);
    expect(find.text(AuthKeyCopy.note), findsOneWidget);
    expect(find.text(AuthKeyCopy.footnote), findsOneWidget);
    expect(find.text(AuthKeyCopy.signInWithZepp), findsOneWidget);
    expect(find.text(AuthKeyCopy.save), findsOneWidget);
    expect(_saveDisabled(tester), isTrue);
    expect(find.byIcon(TdIcons.eye), findsNothing);
  });

  testWidgets('the stored key shows four masked lines and the eye', (
    tester,
  ) async {
    await _pump(tester, AuthKeyFixture.stored());

    expect(find.text('\u2022' * 8), findsNWidgets(4));
    expect(find.byIcon(TdIcons.eye), findsOneWidget);
    expect(find.text(AuthKeyCopy.hint), findsNothing);
  });

  testWidgets('the eye reveals the key in lines of eight', (tester) async {
    await _pump(tester, AuthKeyFixture.stored());

    await tester.tap(find.byIcon(TdIcons.eye));
    await tester.pump();

    expect(find.byIcon(TdIcons.eyeOff), findsOneWidget);
    expect(find.text('a3f29c41'), findsOneWidget);
    expect(find.text('d77b02e8'), findsOneWidget);
    expect(find.text('5b1ac6f0'), findsOneWidget);
    expect(find.text('8d334e72'), findsOneWidget);
  });

  testWidgets('a short typed key is drawn plainly with its count', (
    tester,
  ) async {
    await _pump(tester, AuthKeyFixture.empty());

    await tester.enterText(find.byKey(AuthKeyKeyBlock.inputKey), authKeyShortValue);
    await tester.pump();

    expect(find.text('Needs 32 characters (got 16).'), findsOneWidget);
    expect(find.text('a3f29c41'), findsOneWidget);
    expect(find.text('d77b02e8'), findsOneWidget);
    expect(_saveDisabled(tester), isFalse);
  });

  testWidgets('a non hex key names the allowed characters', (tester) async {
    await _pump(tester, AuthKeyFixture.empty());

    await tester.enterText(
      find.byKey(AuthKeyKeyBlock.inputKey),
      authKeyNotHexValue,
    );
    await tester.pump();

    expect(find.text(AuthKeyCopy.notHex), findsOneWidget);
  });

  testWidgets('Save stays on the screen and reports the save', (tester) async {
    final fixture = AuthKeyFixture.empty();
    await _pump(tester, fixture);
    await tester.enterText(find.byKey(AuthKeyKeyBlock.inputKey), authKeyValue);
    await tester.pump();

    await tester.tap(find.text(AuthKeyCopy.save));
    await tester.pumpAndSettle();

    verify(() => fixture.auth.save(authKeyValue)).called(1);
    verify(() => fixture.band.pairingChanged()).called(1);
    verify(() => fixture.sync.scheduleAutoConnect()).called(1);
    expect(find.text(AuthKeyCopy.savedToast), findsOneWidget);
    expect(find.byIcon(TdIcons.check), findsWidgets);
    expect(find.text('\u2022' * 8), findsNWidgets(4));
  });

  testWidgets('a refused save draws the problem card under the key', (
    tester,
  ) async {
    final fixture = AuthKeyFixture.saveFailed();
    await _pump(tester, fixture);
    await tester.enterText(find.byKey(AuthKeyKeyBlock.inputKey), authKeyValue);
    await tester.pump();

    await tester.tap(find.text(AuthKeyCopy.save));
    await tester.pumpAndSettle();

    expect(find.text(AuthKeyCopy.failedTitle), findsOneWidget);
    expect(find.text(AuthKeyCopy.failedSubtitle), findsOneWidget);
    expect(find.text(AuthKeyCopy.savedToast), findsNothing);
    expect(find.text(AuthKeyCopy.save), findsOneWidget);
  });

  testWidgets('a pending save says saving', (tester) async {
    await _pump(tester, AuthKeyFixture.saving());
    await tester.enterText(find.byKey(AuthKeyKeyBlock.inputKey), authKeyValue);
    await tester.pump();

    await tester.tap(find.text(AuthKeyCopy.save));
    await tester.pump();

    expect(find.text(AuthKeyCopy.saving), findsOneWidget);
    expect(find.byIcon(TdIcons.loader), findsOneWidget);
  });
}
