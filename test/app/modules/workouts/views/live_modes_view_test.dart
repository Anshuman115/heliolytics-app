// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_modes_controller.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

import '../../../core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../live_distance_test_support.dart';
import 'live_modes_scenes.dart';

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
  String stem, {
  TdMode mode = TdMode.light,
}) => _pumpScene(tester, liveModesScenes()[stem]!, mode: mode);

Future<void> _pumpScene(
  WidgetTester tester,
  LiveModesScene scene, {
  TdMode mode = TdMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, LiveModesSceneView(scene)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    _loadAppFonts();
    registerFallbackValue(liveFallbackSession());
  });
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('run intervals shows the rep left and the plan', (
      tester,
    ) async {
      await _pump(tester, '00-run-intervals', mode: mode);

      expect(find.text('Run'), findsOneWidget);
      expect(find.text('Strap 84% \u00b7 GPS \u00b14 m'), findsOneWidget);
      expect(find.text('REC'), findsOneWidget);
      expect(find.text('REP 3 \u00b7 M TO GO'), findsOneWidget);
      expect(find.text('240'), findsOneWidget);
      expect(find.text('164 \u00b7 Z4'), findsOneWidget);
      expect(find.text('REPS 3 OF 6'), findsOneWidget);
      expect(find.text('6 \u00d7 400 m'), findsOneWidget);
      expect(find.text('Then rest'), findsOneWidget);
      expect(find.text('90 s'), findsOneWidget);
      expect(find.text('Rep avg'), findsOneWidget);
      expect(find.text('Km'), findsOneWidget);
      expect(find.text('hold it'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);
      expect(find.text('Hold to stop'), findsOneWidget);
    });

    testWidgets('indoor cardio shows the target zone and time in it', (
      tester,
    ) async {
      await _pump(tester, '01-indoor-cardio', mode: mode);

      expect(find.text('Elliptical'), findsOneWidget);
      expect(find.text('Strap 84% \u00b7 no GPS indoors'), findsOneWidget);
      expect(find.text('HEART RATE'), findsOneWidget);
      expect(find.text('142'), findsOneWidget);
      expect(find.text('Zone 3'), findsOneWidget);
      expect(find.text('TARGET ZONE 3'), findsOneWidget);
      expect(find.text('IN ZONE'), findsOneWidget);
      expect(find.text('12 of 20 min'), findsOneWidget);
      for (final zone in ['Z1', 'Z2', 'Z3', 'Z4', 'Z5']) {
        expect(find.text(zone), findsOneWidget);
      }
      expect(find.text('Time'), findsOneWidget);
      expect(find.text('18:04'), findsOneWidget);
      expect(find.text('Avg HR'), findsOneWidget);
      expect(find.text('136'), findsOneWidget);
      expect(find.text('kcal'), findsOneWidget);
      expect(find.text('164'), findsOneWidget);
      expect(find.text('in the zone'), findsOneWidget);
      expect(find.text('Lap'), findsOneWidget);
    });

    testWidgets('a strength rest counts down with the finished sets', (
      tester,
    ) async {
      await _pump(tester, '02-strength-rest-timer', mode: mode);

      expect(find.text('Strength'), findsOneWidget);
      expect(find.text('Strap 84% \u00b7 Bench press'), findsOneWidget);
      expect(find.text('REST'), findsOneWidget);
      expect(find.text('REST LEFT'), findsOneWidget);
      expect(find.text('1:12'), findsOneWidget);
      expect(find.text('118 \u00b7 down 38'), findsOneWidget);
      expect(find.text('SET 3 OF 4 NEXT'), findsOneWidget);
      expect(find.text('SET CLOCK'), findsOneWidget);
      expect(find.text('Set 1'), findsOneWidget);
      expect(find.text('0:48'), findsOneWidget);
      expect(find.text('10 \u00d7 60 kg'), findsOneWidget);
      expect(find.text('Set 2'), findsOneWidget);
      expect(find.text('0:52'), findsOneWidget);
      expect(find.text('9 \u00d7 60 kg'), findsOneWidget);
      expect(find.text('+30 s'), findsOneWidget);
      expect(find.text('Start set 3'), findsOneWidget);
      expect(find.text('Skip rest'), findsOneWidget);
      expect(find.text('breathe'), findsOneWidget);
    });

    testWidgets('the reps sheet saves a set and has no next exercise', (
      tester,
    ) async {
      await _pump(tester, '03-strength-reps-and-kg', mode: mode);

      expect(find.text('Set 2 done'), findsOneWidget);
      expect(find.text('From your last set'), findsOneWidget);
      expect(find.text('Reps'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(find.text('Weight'), findsOneWidget);
      expect(find.text('60'), findsOneWidget);
      expect(find.text('kg'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('Next exercise'), findsNothing);
    });

    testWidgets('hiit shows the work countdown and every round peak', (
      tester,
    ) async {
      await _pump(tester, '04-hiit-timer', mode: mode);

      expect(find.text('HIIT'), findsOneWidget);
      expect(find.text('Strap 84% \u00b7 Tabata'), findsOneWidget);
      expect(find.text('WORK'), findsOneWidget);
      expect(find.text('WORK \u00b7 SECONDS LEFT'), findsOneWidget);
      expect(find.text('14'), findsOneWidget);
      expect(find.text('171 \u00b7 Z5'), findsOneWidget);
      expect(find.text('THEN 10 S REST'), findsOneWidget);
      expect(find.text('ROUND 5 OF 8'), findsOneWidget);
      expect(find.text('PEAK EACH ROUND'), findsOneWidget);
      expect(find.text('176 bpm'), findsOneWidget);
      expect(find.text('last push'), findsOneWidget);
    });

    testWidgets('the dimmed mind and body frame draws only the time', (
      tester,
    ) async {
      await _pump(tester, '05-mind-and-body-dimmed', mode: mode);

      expect(find.text('Yoga'), findsOneWidget);
      expect(find.text('OF 45 MIN'), findsOneWidget);
      expect(find.text('18:24'), findsOneWidget);
      expect(find.text('62 bpm, down 14'), findsOneWidget);
      expect(find.text('Tap to light up'), findsOneWidget);
      expect(find.byIcon(TdIcons.hand), findsOneWidget);
      expect(find.text('Pause'), findsNothing);
      expect(find.text('REC'), findsNothing);
    });

    testWidgets('a game shows the half, the effort and its periods', (
      tester,
    ) async {
      await _pump(tester, '06-games-periods', mode: mode);

      expect(find.text('Football'), findsOneWidget);
      expect(find.text('Strap 84% \u00b7 2 \u00d7 45 min'), findsOneWidget);
      expect(find.text('1ST HALF'), findsOneWidget);
      expect(find.text('32:10'), findsOneWidget);
      expect(find.text('12:50 LEFT IN HALF'), findsOneWidget);
      expect(find.text('EFFORT'), findsOneWidget);
      expect(find.text('3 of 5'), findsOneWidget);
      expect(find.text('HALVES'), findsOneWidget);
      expect(find.text('412'), findsOneWidget);
      expect(find.text('Peak'), findsOneWidget);
      expect(find.text('176'), findsOneWidget);
      expect(find.text('Hard'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(find.text('Phone can stay in bag'), findsOneWidget);
      expect(find.text('End half'), findsOneWidget);
    });

    testWidgets('a strap that is away keeps recording and offers retry', (
      tester,
    ) async {
      await _pump(tester, '07-strap-away', mode: mode);

      expect(find.text('Elliptical'), findsOneWidget);
      expect(find.text('Strap away \u00b7 no GPS indoors'), findsOneWidget);
      expect(find.text('Strap not connected'), findsOneWidget);
      expect(find.text('Recording goes on'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('TIME'), findsOneWidget);
      expect(find.text('\u2014 bpm'), findsOneWidget);
      expect(find.text('18:04'), findsOneWidget);
      expect(find.text('HEART RATE PAUSED'), findsOneWidget);
      expect(find.text('HEART RATE'), findsOneWidget);
      expect(find.text('Missed minutes sync from strap'), findsOneWidget);
      expect(find.text('Avg HR'), findsOneWidget);
      expect(find.text('Steps'), findsOneWidget);
      expect(find.text('2,140'), findsOneWidget);
      expect(find.text('fills in later'), findsOneWidget);
      expect(find.text('Lap'), findsOneWidget);
    });

    testWidgets('the set clock runs under the set count', (tester) async {
      await _pump(tester, '08-strength-set-clock', mode: mode);

      expect(find.text('SET 3 OF 4'), findsOneWidget);
      expect(find.text('0:42'), findsOneWidget);
      expect(find.text('REST 1:30 AFTER'), findsOneWidget);
      expect(find.text('148 \u00b7 Z3'), findsOneWidget);
      expect(find.text('SETS'), findsOneWidget);
      expect(find.text('Bench press'), findsOneWidget);
      expect(find.text('Set done'), findsOneWidget);
      expect(find.byIcon(TdIcons.check), findsOneWidget);
      expect(find.text('steady'), findsOneWidget);
    });

    testWidgets('the lit mind and body frame shows the heart card', (
      tester,
    ) async {
      await _pump(tester, '09-mind-and-body-lit', mode: mode);

      expect(find.text('Yoga'), findsOneWidget);
      expect(find.text('Strap 84% \u00b7 quiet strap'), findsOneWidget);
      expect(find.text('TIME \u00b7 OF 45 MIN'), findsOneWidget);
      expect(find.text('18:24'), findsOneWidget);
      expect(find.text('62 BPM, DOWN 14'), findsOneWidget);
      expect(find.text('HEART RATE'), findsOneWidget);
      expect(find.text('Screen dims in 10 s'), findsOneWidget);
      expect(find.byIcon(TdIcons.moon), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);
      expect(find.text('settling'), findsOneWidget);
    });
  }

  testWidgets('the dimmed frame lights up on a tap', (tester) async {
    final scene = liveModesScenes()['09-mind-and-body-lit']!;
    await _pumpScene(tester, scene);

    expect(scene.fixture.controller.state, LiveModesState.mindBody);
    scene.fixture.controller.dim();
    await tester.pumpAndSettle();

    expect(find.text('Tap to light up'), findsOneWidget);
    await tester.tap(find.text('Tap to light up'));
    await tester.pumpAndSettle();

    expect(find.text('Tap to light up'), findsNothing);
    expect(find.text('HEART RATE'), findsOneWidget);
  });
}
