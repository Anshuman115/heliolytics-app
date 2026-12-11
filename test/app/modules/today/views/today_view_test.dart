// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/modules/today/views/today_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../today_test_support.dart';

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

Future<void> _pump(
  WidgetTester tester,
  TodayFixture fixture, {
  TdMode mode = TdMode.light,
  TdDayState dayState = TdDayState.on,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  Get.put(fixture.put());
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, dayState, const TodayView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    registerFallbackValue(const DayBundle());
  });
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  testWidgets('a Push day draws the good morning page', (tester) async {
    await _pump(tester, penGoodMorning());

    expect(find.text('Mon 30 Nov'), findsOneWidget);
    expect(find.text('84%'), findsOneWidget);
    expect(find.text('RECOVERY'), findsOneWidget);
    expect(find.text('84'), findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
    expect(find.text('you today'), findsOneWidget);
    expect(find.text('SLEEP'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(find.text('7h 46m'), findsOneWidget);
    expect(find.text('22:58 \u2013 06:44'), findsOneWidget);
    expect(find.text('LOAD'), findsOneWidget);
    expect(find.text('12.4'), findsOneWidget);
    expect(find.text('TRIMP'), findsOneWidget);
    expect(find.text('11,240 steps'), findsOneWidget);
    expect(find.text('BODY'), findsOneWidget);
    expect(find.text('All normal'), findsOneWidget);
    expect(find.text('52'), findsOneWidget);
    expect(find.text('97%'), findsOneWidget);
    expect(find.text('STRESS'), findsOneWidget);
    expect(find.text('Low \u00b7 32'), findsOneWidget);
    expect(find.text('DAY'), findsOneWidget);
    expect(find.text('2,480 kcal'), findsOneWidget);
    expect(find.text('Running'), findsOneWidget);
    expect(find.text('07:10 \u00b7 6.1 km'), findsOneWidget);
    expect(find.text('42m'), findsOneWidget);
    expect(find.text('Walking'), findsOneWidget);
    expect(find.text('18:05 \u00b7 1.2 km'), findsOneWidget);
    expect(find.text('35m'), findsOneWidget);
  });

  testWidgets('a Rest day draws the off morning page', (tester) async {
    await _pump(tester, penOffMorning(), dayState: TdDayState.off);

    expect(find.text('61%'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
    expect(find.text('Rest'), findsOneWidget);
    expect(find.text('woke 4\u00d7'), findsOneWidget);
    expect(find.text('2 off'), findsOneWidget);
    expect(find.text('31\u2193'), findsOneWidget);
    expect(find.text('62\u2191'), findsOneWidget);
    expect(find.text('+0.7'), findsOneWidget);
    expect(find.text('16.1'), findsOneWidget);
    expect(find.text('96%'), findsOneWidget);
    expect(find.text('6h 02m'), findsOneWidget);
    expect(find.text('58'), findsOneWidget);
    expect(find.text('00:48 \u2013 06:50'), findsOneWidget);
    expect(find.text('3,410 steps'), findsOneWidget);
    expect(find.text('Med \u00b7 41'), findsOneWidget);
    expect(find.text('1,910 kcal'), findsOneWidget);
    expect(find.text('Walking'), findsOneWidget);
    expect(find.text('12:40'), findsOneWidget);
    expect(find.text('20m'), findsOneWidget);
  });

  testWidgets('a Train day draws the moderate page', (tester) async {
    await _pump(tester, penModerate());

    expect(find.text('72'), findsOneWidget);
    expect(find.text('Train'), findsOneWidget);
    expect(find.text('steady'), findsOneWidget);
    expect(find.text('All normal'), findsOneWidget);
    expect(find.text('Low \u00b7 37'), findsOneWidget);
    expect(find.text('Ride'), findsOneWidget);
    expect(find.text('17:20 \u00b7 12 km'), findsOneWidget);
    expect(find.text('48m'), findsOneWidget);
    expect(find.text('08:05'), findsOneWidget);
    expect(find.text('22m'), findsOneWidget);
  });

  testWidgets('a quiet request draws the loading skeletons', (tester) async {
    final fixture = TodayFixture()..pending = true;
    await _pump(tester, fixture);

    expect(find.text('Mon 30 Nov'), findsOneWidget);
    expect(find.text('\u2026'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('RECOVERY'), findsOneWidget);
    expect(find.text('syncing'), findsOneWidget);
    expect(find.text('SLEEP'), findsNothing);
    expect(find.text('LOAD'), findsNothing);
    expect(find.text('BODY'), findsOneWidget);
    expect(find.text('Loading'), findsOneWidget);
    expect(find.text('STRESS'), findsNothing);
    expect(find.text('DAY'), findsNothing);
    expect(find.text('All normal'), findsNothing);
  });

  testWidgets('a failed load draws the error and last good day cards', (
    tester,
  ) async {
    await _pump(tester, penFailedToLoad());

    expect(find.text('Offline'), findsOneWidget);
    expect(find.text("Couldn't load today"), findsOneWidget);
    expect(find.text('Check your connection.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Cloud API settings'), findsOneWidget);
    expect(find.text('WAITING FOR SYNC'), findsOneWidget);
    expect(find.text('2 days'), findsOneWidget);
    expect(find.text('Last good day'), findsOneWidget);
    expect(find.text('Sat 28'), findsOneWidget);
    expect(find.text('RECOVERY'), findsNothing);
    expect(find.text('STRESS'), findsNothing);
  });

  testWidgets('a missing Cloud API draws the strip over the day', (tester) async {
    await _pump(tester, penCloudApiNotSet());

    expect(find.text('84%'), findsOneWidget);
    expect(find.text('Cloud API not set'), findsOneWidget);
    expect(find.text('Add URL and key'), findsOneWidget);
    expect(find.text('Set up'), findsOneWidget);
    expect(find.text('RECOVERY'), findsOneWidget);
    expect(find.text('84'), findsOneWidget);
    expect(find.text('STRESS'), findsNothing);
    expect(find.text('DAY'), findsOneWidget);
  });

  testWidgets('an empty day draws the sync card and its preview', (
    tester,
  ) async {
    await _pump(tester, penNoData());

    expect(find.text('Mon 30 Nov'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('no data'), findsOneWidget);
    expect(find.text('No data yet'), findsOneWidget);
    expect(find.text('Sync to fill this day.'), findsOneWidget);
    expect(find.text('Sync now'), findsOneWidget);
    expect(find.text('AFTER SYNC'), findsOneWidget);
    expect(find.text('3 cards'), findsOneWidget);
    expect(find.text('Sleep'), findsOneWidget);
    expect(find.text('Recovery'), findsOneWidget);
    expect(find.text('Body'), findsOneWidget);
    expect(find.text('RECOVERY'), findsOneWidget);
    expect(find.text('SLEEP'), findsNothing);
  });

  testWidgets('a learning baseline draws the nights and the chip', (
    tester,
  ) async {
    await _pump(tester, penBaselineLearning());

    expect(find.text('3 of 14'), findsOneWidget);
    expect(find.text('Learning'), findsOneWidget);
    expect(find.text('Calibrating'), findsOneWidget);
    expect(find.text('Baseline · 14 nights'), findsOneWidget);
    expect(find.text('learning you'), findsOneWidget);
    expect(find.text('SLEEP'), findsOneWidget);
    expect(find.text('STRESS'), findsOneWidget);
  });

  testWidgets('a withheld score draws the placeholder and the chip', (
    tester,
  ) async {
    await _pump(tester, penNoReadiness());

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('No score'), findsOneWidget);
    expect(find.text('no score'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);
    expect(find.text('SLEEP'), findsOneWidget);
    expect(find.text('STRESS'), findsOneWidget);
    expect(find.text('Low · 32'), findsOneWidget);
  });

  testWidgets('the dark mode draws the same page', (tester) async {
    await _pump(tester, penGoodMorning(), mode: TdMode.dark);

    expect(find.text('84'), findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
    expect(find.text('All normal'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);
    expect(find.text('Fair'), findsOneWidget);
    expect(find.text('Low'), findsOneWidget);
  });
}
