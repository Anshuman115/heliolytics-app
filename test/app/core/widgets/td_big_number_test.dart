// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_big_number.dart';
import 'package:heliolytics/app/core/widgets/td_dot_digits.dart';
import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

import '../support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../../../support/memory_settings.dart';

NumberStyleStorage _storage(NumberStyle style) {
  final storage = NumberStyleStorage(testSettings);
  storage.style.value = style;
  Get.put<NumberStyleStorage>(storage, permanent: true);
  return storage;
}

Widget _app(Widget child) => MaterialApp(
  home: themed(TdMode.light, TdDayState.on, Center(child: child)),
);

Widget _number({bool fit = false}) => TdBigNumber(
  value: '7,480',
  fit: fit,
  style: const TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsDisplay,
    fontWeight: TdWeight.fwBold,
    color: Color(0xFF000000),
    height: 1,
  ),
);

void main() {
  tearDown(resetGetx);

  testWidgets('without a stored choice the number stays plain text', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_number()));

    expect(find.text('7,480'), findsOneWidget);
    expect(find.byType(TdDotDigits), findsNothing);
  });

  testWidgets('the Dots choice draws the number as dots', (tester) async {
    _storage(NumberStyle.dots);
    await tester.pumpWidget(_app(_number()));

    expect(find.text('7,480'), findsNothing);
    expect(find.byType(TdDotDigits), findsOneWidget);
    expect(find.bySemanticsLabel('7,480'), findsOneWidget);
  });

  testWidgets('changing the style redraws the number without a restart', (
    tester,
  ) async {
    final storage = _storage(NumberStyle.plain);
    await tester.pumpWidget(_app(_number()));
    expect(find.text('7,480'), findsOneWidget);
    expect(find.byType(TdDotDigits), findsNothing);

    await storage.setStyle(NumberStyle.dots);
    await tester.pump();
    expect(find.text('7,480'), findsNothing);
    expect(find.byType(TdDotDigits), findsOneWidget);
    expect(find.bySemanticsLabel('7,480'), findsOneWidget);

    await storage.setStyle(NumberStyle.plain);
    await tester.pump();
    expect(find.text('7,480'), findsOneWidget);
    expect(find.byType(TdDotDigits), findsNothing);
  });

  testWidgets('a reopened app reads the dots choice from the phone', (
    tester,
  ) async {
    final settings = await openMemorySettings();
    final first = NumberStyleStorage(settings);
    Get.put<NumberStyleStorage>(first, permanent: true);
    await first.setStyle(NumberStyle.dots);
    Get.delete<NumberStyleStorage>(force: true);

    final reopened = NumberStyleStorage(await SettingsStore.open());
    Get.put<NumberStyleStorage>(reopened, permanent: true);
    await tester.pumpWidget(_app(_number()));

    expect(find.byType(TdDotDigits), findsOneWidget);
    expect(find.text('7,480'), findsNothing);
  });

  testWidgets('a missing value stays a plain dash', (tester) async {
    _storage(NumberStyle.dots);
    await tester.pumpWidget(
      _app(
        const TdBigNumber(
          value: '\u2014',
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsDisplaySm,
            fontWeight: TdWeight.fwBold,
            color: Color(0xFF000000),
          ),
        ),
      ),
    );

    expect(find.text('\u2014'), findsOneWidget);
    expect(find.byType(TdDotDigits), findsNothing);
  });

  testWidgets('a narrow box and a larger text size shrink the dots, not clip', (
    tester,
  ) async {
    _storage(NumberStyle.dots);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: 80,
              child: TdBigNumber(
                value: '22:45',
                fit: true,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsDisplay,
                  fontWeight: TdWeight.fwBold,
                  color: Color(0xFF000000),
                  height: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(
      tester.widget<FittedBox>(find.byType(FittedBox)).fit,
      BoxFit.scaleDown,
    );
    expect(tester.getSize(find.byType(TdDotDigits)).width, greaterThan(80));
  });
}
