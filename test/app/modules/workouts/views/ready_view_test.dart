// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../workouts_ready_support.dart';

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

Future<ReadyController> _pump(
  WidgetTester tester,
  ReadyScreenFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  addTearDown(resetGetx);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const ReadyView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUpAll(() async {
    registerReadyFallbacks();
    await _loadAppFonts();
  });
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('a distance setup draws the distance goal frame', (
      tester,
    ) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.distance(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.distanceGoal);
      expect(find.text('DISTANCE GOAL'), findsOneWidget);
      expect(find.text('5.0'), findsOneWidget);
      expect(find.text('km'), findsOneWidget);
      expect(find.text('A buzz at halfway and 5 km'), findsOneWidget);
      expect(find.text('About 31 min at your pace'), findsOneWidget);
      expect(find.text('42:18'), findsOneWidget);
      expect(find.text('6.9 km'), findsOneWidget);
      expect(find.text('monday took 42:18'), findsOneWidget);
      expect(find.text('Start run'), findsOneWidget);
    });

    testWidgets('a time setup draws the time goal frame', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.time(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.timeGoal);
      expect(find.text('TIME GOAL'), findsOneWidget);
      expect(find.text('30'), findsWidgets);
      expect(find.text('Ends about 18:40'), findsOneWidget);
      expect(find.text('A buzz at halfway'), findsOneWidget);
      expect(find.text('28:10'), findsOneWidget);
      expect(find.text('310'), findsOneWidget);
      expect(find.text('28:10 last time'), findsOneWidget);
      expect(find.text('Start rowing'), findsOneWidget);
      expect(find.text('Outdoor'), findsNothing);
    });

    testWidgets('a zone setup draws the zone goal frame', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.zone(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.heartRateZoneGoal);
      expect(find.text('ZONE GOAL'), findsOneWidget);
      expect(find.text('2\u20133'), findsOneWidget);
      expect(find.text('Your zones'), findsOneWidget);
      expect(find.text('Z1'), findsOneWidget);
      expect(find.text('Z5'), findsOneWidget);
      expect(find.text('1:05:20'), findsOneWidget);
      expect(find.text('24.1 km'), findsOneWidget);
      expect(find.text('Start outdoor ride'), findsOneWidget);
      expect(find.text('Outdoor'), findsOneWidget);
    });

    testWidgets('an interval setup draws the interval frame', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.intervals(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.runIntervals);
      expect(find.text('INTERVALS'), findsOneWidget);
      expect(find.text('6'), findsOneWidget);
      expect(find.text('\u00d7 400 m'), findsOneWidget);
      expect(find.text('Buzz each rep \u00b7 2.4 km total'), findsOneWidget);
      expect(find.text('Each rep'), findsOneWidget);
      expect(find.text('Rest'), findsOneWidget);
      expect(find.text('Tue intervals'), findsOneWidget);
      expect(find.text('Hill reps'), findsOneWidget);
      expect(find.text('Start intervals'), findsOneWidget);
    });

    testWidgets('the goal tabs change the frame', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.distance(),
        mode: mode,
      );

      await tester.tap(find.text('Time').first);
      await tester.pumpAndSettle();
      expect(controller.state, ReadyPageState.timeGoal);
      expect(find.text('TIME GOAL'), findsOneWidget);

      await tester.tap(find.text('Intervals'));
      await tester.pumpAndSettle();
      expect(controller.state, ReadyPageState.runIntervals);
      expect(find.text('INTERVALS'), findsOneWidget);
    });
  }
}
