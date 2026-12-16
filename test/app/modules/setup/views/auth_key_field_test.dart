// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/modules/setup/controllers/setup_controller.dart';
import 'package:heliolytics/app/modules/setup/views/auth_key_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import '../support/setup_test_services.dart';

const _key = '4A9F22B1C0D38E7F5A162C9B44DE10F2';
const _formatted = '4A9F 22B1 C0D3 8E7F\n5A16 2C9B 44DE 10F2';

void main() {
  setUpAll(() async {
    registerFallbackValue(const UserProfile());
    await loadOpenPencilFonts();
  });
  tearDown(resetGetx);

  group('cursor', () {
    testWidgets('a backspace in the middle keeps the cursor in the middle', (
      tester,
    ) async {
      await _pump(tester, _controllerWith(_key));
      await tester.tap(find.byType(TextField));
      await tester.pump();

      // The engine sends the text without the 5th character, cursor after 4.
      final cut = _formatted.replaceRange(5, 6, '');
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: cut,
          selection: const TextSelection.collapsed(offset: 5),
        ),
      );
      await tester.pump();

      final value = _field(tester).controller.value;
      expect(
        _compact(value.text),
        '${_key.substring(0, 4)}${_key.substring(5)}',
      );
      expect(value.selection.isCollapsed, isTrue);
      expect(
        _compact(value.text.substring(0, value.selection.baseOffset)),
        _key.substring(0, 4),
      );
      expect(value.selection.baseOffset, isNot(value.text.length));
    });

    testWidgets('a character typed in the middle moves the cursor after it', (
      tester,
    ) async {
      await _pump(tester, _controllerWith(_key));
      await tester.tap(find.byType(TextField));
      await tester.pump();

      final grown = _formatted.replaceRange(6, 6, 'E');
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: grown,
          selection: const TextSelection.collapsed(offset: 7),
        ),
      );
      await tester.pump();

      final value = _field(tester).controller.value;
      expect(
        _compact(value.text.substring(0, value.selection.baseOffset)),
        '${_key.substring(0, 5)}E',
      );
      expect(value.selection.baseOffset, isNot(value.text.length));
    });

    testWidgets('a key set from outside keeps the focused cursor position', (
      tester,
    ) async {
      final controller = _controllerWith(_key);
      await _pump(tester, controller);
      await tester.tap(find.byType(TextField));
      await tester.pump();
      _field(tester).controller.selection = const TextSelection.collapsed(
        offset: 6,
      );
      await tester.pump();

      controller.setAuthKey(_key.toLowerCase());
      await tester.pump();

      final value = _field(tester).controller.value;
      expect(value.text, _formatted.toLowerCase());
      expect(value.selection.baseOffset, 6);
    });
  });

  group('growth at 360 px', () {
    testWidgets('a shown 32-character key is fully visible and never scrolls', (
      tester,
    ) async {
      await _pump(tester, _controllerWith(_key), width: 360);

      expect(_field(tester).controller.text, _formatted);
      _expectNoScroll(tester);
    });

    testWidgets('a shown key grows when the phone scales text up', (
      tester,
    ) async {
      await _pump(tester, _controllerWith(_key), width: 360, textScale: 1.8);

      expect(_field(tester).controller.text, _formatted);
      _expectNoScroll(tester);
    });

    testWidgets('a hidden key does not scroll either', (tester) async {
      await _pump(tester, _controllerWith(_key), width: 360);
      await tester.tap(find.byIcon(TdIcons.eyeOff));
      await tester.pump();

      expect(_field(tester).obscureText, isTrue);
      _expectNoScroll(tester);
    });
  });
}

SetupController _controllerWith(String key) {
  final services = SetupTestServices();
  addTearDown(services.dispose);
  return services.create()..setAuthKey(key);
}

EditableText _field(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText));

String _compact(String value) => value.replaceAll(RegExp(r'\s'), '');

void _expectNoScroll(WidgetTester tester) {
  final render = tester
      .state<EditableTextState>(find.byType(EditableText))
      .renderEditable;
  expect(render.offset.pixels, 0);
  expect(render.maxScrollExtent, 0);
}

Future<void> _pump(
  WidgetTester tester,
  SetupController controller, {
  double width = 800,
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 1600);
  addTearDown(tester.view.reset);
  Get.put(controller);
  await tester.pumpWidget(
    MaterialApp(
      theme: tdTheme(TdMode.light, TdDayState.on),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const AuthKeyView(),
    ),
  );
  await tester.pumpAndSettle();
}
