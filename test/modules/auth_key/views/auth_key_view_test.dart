// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/auth_key/controllers/auth_key_controller.dart';
import 'package:heliolytics/modules/auth_key/views/auth_key_copy.dart';
import 'package:heliolytics/modules/auth_key/views/auth_key_key_block.dart';
import 'package:heliolytics/modules/zepp_sign_in/views/zepp_sign_in_copy.dart';
import 'package:heliolytics/modules/auth_key/views/auth_key_settings_view.dart';
import 'package:heliolytics/modules/zepp_sign_in/views/zepp_link_row.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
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
    expect(find.text(ZeppSignInCopy.entry), findsOneWidget);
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
    expect(find.text('a3f29c41\nd77b02e8'), findsOneWidget);
    expect(_saveDisabled(tester), isTrue);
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

    verify(() => fixture.setup.saveAuthKey(authKeyValue)).called(1);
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

  testWidgets('tapping a masked stored key opens an editable field with a visible cursor', (
    tester,
  ) async {
    await _pump(tester, AuthKeyFixture.stored());

    await tester.tap(find.byKey(AuthKeyKeyBlock.maskedTapKey));
    await tester.pump();

    expect(find.byType(Opacity), findsNothing);
    expect(find.byKey(AuthKeyKeyBlock.clearKey), findsOneWidget);
    final field = tester.widget<TextField>(find.byKey(AuthKeyKeyBlock.inputKey));
    expect(field.cursorColor, isNot(Colors.transparent));
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.focusNode.hasFocus, isTrue);
    expect(
      editable.controller.text,
      'a3f29c41\nd77b02e8\n5b1ac6f0\n8d334e72',
    );
  });

  testWidgets('inserting in the middle of a 32-char key then deleting saves the replacement', (
    tester,
  ) async {
    final fixture = AuthKeyFixture.stored();
    await _pump(tester, fixture);

    await tester.tap(find.byKey(AuthKeyKeyBlock.maskedTapKey));
    await tester.pump();

    const formatted = 'a3f29c41\nd77b02e8\n5b1ac6f0\n8d334e72';
    // Insert 'e' after the 5th char (`9`) -> 33 characters, cursor stays at offset 6.
    final inserted = formatted.replaceRange(5, 5, 'e');
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: inserted,
        selection: const TextSelection.collapsed(offset: 6),
      ),
    );
    await tester.pump();

    expect(find.text('Needs 32 characters (got 33).'), findsOneWidget);
    var value = tester.widget<EditableText>(find.byType(EditableText)).controller.value;
    expect(value.selection.baseOffset, 6);

    // Delete the old 5th char (`9`) before `e` -> 32 characters, cursor stays in the middle.
    final replaced = value.text.replaceRange(4, 5, '');
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: replaced,
        selection: const TextSelection.collapsed(offset: 5),
      ),
    );
    await tester.pump();

    value = tester.widget<EditableText>(find.byType(EditableText)).controller.value;
    expect(value.selection.baseOffset, 5);
    expect(find.text('Needs 32 characters (got 33).'), findsNothing);

    await tester.tap(find.text(AuthKeyCopy.save));
    await tester.pumpAndSettle();

    const expectedKey = 'a3f2ec41d77b02e85b1ac6f08d334e72';
    verify(() => fixture.setup.saveAuthKey(expectedKey)).called(1);
    expect(find.text(AuthKeyCopy.savedToast), findsOneWidget);
  });

  testWidgets('tapping Clear empties a stored key and lets a fresh key be saved', (
    tester,
  ) async {
    final fixture = AuthKeyFixture.stored();
    await _pump(tester, fixture);

    await tester.tap(find.byKey(AuthKeyKeyBlock.maskedTapKey));
    await tester.pump();
    await tester.tap(find.byKey(AuthKeyKeyBlock.clearKey));
    await tester.pump();

    expect(find.text(AuthKeyCopy.hint), findsOneWidget);
    expect(_saveDisabled(tester), isTrue);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );

    const replacement = '11112222333344445555666677778888';
    await tester.enterText(find.byKey(AuthKeyKeyBlock.inputKey), replacement);
    await tester.pump();
    await tester.tap(find.text(AuthKeyCopy.save));
    await tester.pumpAndSettle();

    verify(() => fixture.setup.saveAuthKey(replacement)).called(1);
    expect(find.text(AuthKeyCopy.savedToast), findsOneWidget);
  });

  testWidgets('typing from empty keeps focus across the transition to key lines', (
    tester,
  ) async {
    await _pump(tester, AuthKeyFixture.empty());

    await tester.tap(find.byKey(AuthKeyKeyBlock.inputKey));
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'a',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    await tester.pump();

    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.focusNode.hasFocus, isTrue);
    expect(editable.controller.text, 'a');
  });

  testWidgets('tapping eye while editing re-masks the key without losing the draft', (
    tester,
  ) async {
    final controller = await _pump(tester, AuthKeyFixture.stored());

    await tester.tap(find.byKey(AuthKeyKeyBlock.maskedTapKey));
    await tester.pump();
    const edited = 'b3f29c41d77b02e85b1ac6f08d334e72';
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: edited,
        selection: TextSelection.collapsed(offset: edited.length),
      ),
    );
    await tester.pump();

    await tester.tap(find.byIcon(TdIcons.eyeOff));
    await tester.pump();

    expect(find.text('\u2022' * 8), findsNWidgets(4));
    expect(controller.keyText, edited);
    expect(find.byKey(AuthKeyKeyBlock.clearKey), findsNothing);
  });

  group('Zepp link', () {
    TdPill pill(WidgetTester tester) =>
        tester.widget<TdPill>(find.byKey(ZeppLinkRow.pillKey));

    testWidgets('05: the link row sits under the key with its lead line', (
      tester,
    ) async {
      final controller = await _pump(tester, AuthKeyFixture.zeppReady());
      controller.clearDraft();
      controller.stopEditing();
      await tester.pump();

      expect(find.text(ZeppSignInCopy.pasteOr), findsOneWidget);
      expect(find.text(ZeppSignInCopy.entry), findsOneWidget);
      expect(find.text(AuthKeyCopy.note), findsOneWidget);
      expect(find.text(ZeppSignInCopy.filledNote), findsNothing);
      expect(pill(tester).tone, PillTone.ink);
      expect(pill(tester).onTap, isNotNull);
    });

    testWidgets('while sign in is not built the pill is drawn disabled', (
      tester,
    ) async {
      await _pump(tester, AuthKeyFixture.empty());

      expect(pill(tester).tone, PillTone.well);
      expect(pill(tester).onTap, isNull);
    });

    testWidgets('07: a key from Zepp shows the chip, the new lines and Save', (
      tester,
    ) async {
      final controller = await _pump(tester, AuthKeyFixture.zeppReady());
      controller.clearDraft();
      controller.stopEditing();

      controller.fillFromZepp(authKeyValue);
      await tester.pump();

      expect(find.text(ZeppSignInCopy.fromZeppChip), findsOneWidget);
      expect(find.text(ZeppSignInCopy.fetched), findsOneWidget);
      expect(find.text(ZeppSignInCopy.entryAgain), findsOneWidget);
      expect(find.text(ZeppSignInCopy.filledNote), findsOneWidget);
      expect(find.text(AuthKeyCopy.note), findsNothing);
      expect(find.text(AuthKeyCopy.footnote), findsOneWidget);
      expect(find.text('\u2022' * 8), findsNWidgets(4));
      expect(find.byIcon(TdIcons.eye), findsOneWidget);
      expect(_saveDisabled(tester), isFalse);
    });

    testWidgets('07: the eye in the card shows the key and hides it again', (
      tester,
    ) async {
      final controller = await _pump(tester, AuthKeyFixture.zeppReady());
      controller.fillFromZepp(authKeyValue);
      await tester.pump();

      await tester.tap(find.byIcon(TdIcons.eye));
      await tester.pump();
      expect(find.text('a3f29c41'), findsOneWidget);
      expect(find.byIcon(TdIcons.eyeOff), findsOneWidget);

      await tester.tap(find.byIcon(TdIcons.eyeOff));
      await tester.pump();
      expect(find.text('\u2022' * 8), findsNWidgets(4));
    });

    testWidgets('07: tapping the lines edits the key and drops the chip once '
        'typing starts', (tester) async {
      final controller = await _pump(tester, AuthKeyFixture.zeppReady());
      controller.fillFromZepp(authKeyValue);
      await tester.pump();

      await tester.tap(find.byKey(AuthKeyKeyBlock.maskedTapKey));
      await tester.pump();
      expect(find.byKey(AuthKeyKeyBlock.inputKey), findsOneWidget);

      await tester.enterText(find.byKey(AuthKeyKeyBlock.inputKey), authKeyShortValue);
      await tester.pump();

      expect(find.text(ZeppSignInCopy.fromZeppChip), findsNothing);
      expect(find.text(ZeppSignInCopy.filledNote), findsNothing);
      expect(find.text(AuthKeyCopy.note), findsOneWidget);
    });

    testWidgets('07: Save stores the key from Zepp and shows the toast', (
      tester,
    ) async {
      final fixture = AuthKeyFixture.zeppReady();
      final controller = await _pump(tester, fixture);
      controller.fillFromZepp(authKeyValue);
      await tester.pump();

      await tester.tap(find.text(AuthKeyCopy.save));
      await tester.pumpAndSettle();

      verify(() => fixture.setup.saveAuthKey(authKeyValue)).called(1);
      expect(find.text(AuthKeyCopy.savedToast), findsOneWidget);
      expect(find.text(ZeppSignInCopy.filledNote), findsNothing);
    });

    testWidgets('07: a second tap on Save while it runs stores nothing more', (
      tester,
    ) async {
      final fixture = AuthKeyFixture.saving();
      final controller = await _pump(tester, fixture);
      controller.fillFromZepp(authKeyValue);
      await tester.pump();

      await tester.tap(find.text(AuthKeyCopy.save));
      await tester.pump();
      await tester.tap(find.text(AuthKeyCopy.saving));
      await tester.pump();

      verify(() => fixture.setup.saveAuthKey(authKeyValue)).called(1);
    });
  });

  testWidgets('leaving with a typed key asks before dropping it', (
    tester,
  ) async {
    await _pump(tester, AuthKeyFixture.empty());
    await tester.enterText(find.byKey(AuthKeyKeyBlock.inputKey), authKeyValue);
    await tester.pump();

    await tester.tap(find.byIcon(TdIcons.chevronLeft));
    await tester.pumpAndSettle();

    expect(find.text(TdDiscardScope.title), findsOneWidget);
  });
}
