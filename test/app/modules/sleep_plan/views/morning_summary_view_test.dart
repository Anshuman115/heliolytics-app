// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/morning_summary_controller.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/morning_summary_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import 'sleep_rows_test_support.dart';

Future<void> _pump(WidgetTester tester, Widget view) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(TdMode.light, TdDayState.on, view),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _loadAppFonts() async {
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    if (!const {'Space Grotesk', 'Caveat', 'Space Mono'}.contains(family)) {
      continue;
    }
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

void main() {
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  testWidgets('a night that met the need draws the plan hit frame', (
    tester,
  ) async {
    final controller = MorningSummaryFixture.hit().put();

    await _pump(tester, const MorningSummaryView());

    expect(controller.pageState, MorningSummaryPageState.hitThePlan);
    expect(find.text('MON 30 NOV'), findsOneWidget);
    expect(find.text('7h 46m'), findsNWidgets(2));
    expect(find.text('Need 7h 30m'), findsOneWidget);
    expect(find.text('plan hit'), findsNWidgets(2));
    expect(find.text('+13m'), findsOneWidget);
    expect(find.text('+14m'), findsOneWidget);
    expect(find.text('+16m'), findsOneWidget);
    expect(find.text('Buzzed 06:30'), findsOneWidget);
    expect(find.text('Up 06:44 after a tap.'), findsOneWidget);
    expect(find.text('Open night'), findsOneWidget);
  });

  testWidgets('a late night draws the missed frame and the wind down', (
    tester,
  ) async {
    final controller = MorningSummaryFixture.missed().put();

    await _pump(tester, const MorningSummaryView());

    expect(controller.pageState, MorningSummaryPageState.missed);
    expect(find.text('THU 3 DEC'), findsOneWidget);
    expect(find.text('6h 02m'), findsNWidgets(2));
    expect(find.text('1h 28m short'), findsOneWidget);
    expect(find.text('+2h 03m'), findsOneWidget);
    expect(find.text('+20m'), findsOneWidget);
    expect(find.text('\u22121h 28m'), findsOneWidget);
    expect(find.text('Up 06:50 after 3 taps.'), findsOneWidget);
    expect(find.text('Wind down 30m earlier'), findsOneWidget);
    expect(find.text('late night'), findsOneWidget);
  });

  testWidgets('an early wake draws the alarm stayed set', (tester) async {
    final controller = MorningSummaryFixture.wokeBeforeAlarm().put();

    await _pump(tester, const MorningSummaryView());

    expect(controller.pageState, MorningSummaryPageState.wokeBeforeAlarm);
    expect(find.text('FRI 4 DEC'), findsOneWidget);
    expect(find.text('Up 06:12 \u00b7 alarm 06:30'), findsOneWidget);
    expect(find.text('9m short'), findsOneWidget);
    expect(find.text('\u221218m'), findsOneWidget);
    expect(find.text('\u22129m'), findsOneWidget);
    expect(find.text('Buzz set \u00b7 06:30'), findsOneWidget);
    expect(find.text('Alarm stays set.'), findsOneWidget);
    expect(find.text('up early'), findsOneWidget);
    expect(find.text('Open night'), findsOneWidget);
  });

  testWidgets('a short night without a late or early edge uses the missed '
      'layout', (tester) async {
    final controller = MorningSummaryFixture.aLittleShort().put();

    await _pump(tester, const MorningSummaryView());

    expect(controller.pageState, MorningSummaryPageState.aLittleShort);
    expect(find.text('7h 00m'), findsNWidgets(2));
    expect(find.text('30m short'), findsOneWidget);
    expect(find.text('Wind down 30m earlier'), findsOneWidget);
  });
}
