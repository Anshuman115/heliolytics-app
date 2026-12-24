import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_time_picker.dart';

import '../../support/display_prefs.dart';
import '../support/component_harness.dart';

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(Get.reset);

  Future<void> open(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: tdTheme(TdMode.dark, TdDayState.on),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showTdTimePicker(
              context,
              const TimeOfDay(hour: 17, minute: 21),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the picked time fits its boxes on the 12-hour clock', (
    tester,
  ) async {
    await chooseDisplayPrefs(timeFormat: '12h');
    await open(tester);
    expect(find.text('AM'), findsOneWidget);
    // Material draws each box 80 high and 96 wide on this clock.
    final minutes = tester.getSize(find.text('21'));
    expect(minutes.height, lessThanOrEqualTo(80));
    expect(minutes.width, lessThanOrEqualTo(96));
  });

  testWidgets('the 24-hour clock has no AM or PM', (tester) async {
    await chooseDisplayPrefs(timeFormat: '24h');
    await open(tester);
    expect(find.text('AM'), findsNothing);
    expect(find.text('17'), findsWidgets);
  });
}
