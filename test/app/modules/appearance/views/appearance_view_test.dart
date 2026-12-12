// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/modules/appearance/controllers/appearance_controller.dart';
import 'package:heliolytics/app/modules/appearance/views/appearance_copy.dart';
import 'package:heliolytics/app/modules/appearance/views/appearance_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../appearance_test_support.dart';

Future<AppearanceController> _pump(
  WidgetTester tester,
  AppearanceFixture fixture,
) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(TdMode.light, TdDayState.on, const AppearanceView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  tearDown(resetGetx);

  testWidgets('the plain choice draws the numbers hero and both previews', (
    tester,
  ) async {
    await _pump(tester, AppearanceFixture.numbers());

    expect(find.text(AppearanceCopy.plain), findsNWidgets(3));
    expect(find.text(AppearanceCopy.numbersChip), findsOneWidget);
    expect(find.text(AppearanceCopy.plainSub), findsOneWidget);
    expect(find.byType(TdDotDigits), findsOneWidget);
    expect(find.text(AppearanceCopy.numbersHelp), findsOneWidget);
    expect(find.text(AppearanceCopy.auto), findsNWidgets(2));
    expect(
      find.text(AppearanceCopy.themeHelp(ThemeMode.system)),
      findsOneWidget,
    );
  });

  testWidgets('choosing dots stores the style and shows the toast', (
    tester,
  ) async {
    final controller = await _pump(tester, AppearanceFixture.numbers());

    await tester.tap(find.text(AppearanceCopy.dots));
    await tester.pumpAndSettle();

    expect(controller.numberStyle.value, NumberStyle.dots);
    expect(controller.pageState, AppearancePageState.saved);
    expect(find.text(AppearanceCopy.savedToast), findsOneWidget);
    expect(find.text(AppearanceCopy.dotsSub), findsOneWidget);
  });

  testWidgets('the dark theme draws its word and tile', (tester) async {
    await _pump(tester, AppearanceFixture.themeDark());

    expect(find.text(AppearanceCopy.dark), findsWidgets);
    expect(find.text(AppearanceCopy.themeChip), findsOneWidget);
    expect(find.text(AppearanceCopy.darkSub), findsOneWidget);
    expect(find.text(AppearanceCopy.alwaysDark), findsOneWidget);
    expect(find.text(AppearanceCopy.themeCaption), findsOneWidget);
  });

  testWidgets('the saved fixture keeps both cards and pins the toast', (
    tester,
  ) async {
    await _pump(tester, AppearanceFixture.saved());

    expect(find.text(AppearanceCopy.dotsSub), findsOneWidget);
    expect(find.text(AppearanceCopy.savedToast), findsOneWidget);
    expect(find.byType(TdDotDigits), findsOneWidget);
  });
}
