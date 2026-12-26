// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../live_distance_test_support.dart';
import '../live_modes_test_support.dart';
import 'live_modes_scenes.dart';

Future<LiveModesFixture> _pump(
  WidgetTester tester,
  LiveModesScene scene, {
  TdMode mode = TdMode.light,
  Size size = const Size(360, 760),
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: size,
        child: themed(mode, TdDayState.on, LiveModesSceneView(scene)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return scene.fixture;
}

void main() {
  setUpAll(() async {
    await loadOpenPencilFonts();
    registerFallbackValue(liveFallbackSession());
  });
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('a game counts up with no period, break or goal', (
      tester,
    ) async {
      await _pump(tester, liveModesScene('10-free'), mode: mode);

      expect(find.text('Badminton'), findsOneWidget);
      expect(find.text('Strap 84%'), findsOneWidget);
      expect(find.text('REC'), findsOneWidget);
      expect(find.text('TIME'), findsOneWidget);
      expect(find.text('32:10'), findsOneWidget);
      expect(find.text('AVG 148 BPM'), findsOneWidget);
      expect(find.text('147 \u00b7 Z3'), findsOneWidget);
      expect(find.text('412'), findsOneWidget);
      expect(find.text('176'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);
      expect(find.text('Stop'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a strap that is away keeps recording and offers retry', (
      tester,
    ) async {
      await _pump(tester, liveModesScene('07-strap-away'), mode: mode);

      expect(find.text('Strap away'), findsOneWidget);
      expect(find.text('Strap not connected'), findsOneWidget);
      expect(find.text('Recording goes on'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('18:04'), findsOneWidget);
      expect(find.text('HEART RATE PAUSED'), findsOneWidget);
      expect(find.text('Missed minutes sync from strap'), findsOneWidget);
      expect(find.text('2,140'), findsOneWidget);
      expect(find.text('Stop'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('one tap on Stop asks, and Keep going goes on', (tester) async {
    final fixture = await _pump(tester, liveModesScene('10-free'));

    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(find.text('End badminton?'), findsOneWidget);
    expect(find.text('32:10 so far, still recording'), findsOneWidget);
    expect(fixture.recorder.isRunning, isTrue);

    await tester.tap(find.text('Keep going'));
    await tester.pumpAndSettle();
    expect(find.text('End badminton?'), findsNothing);
    expect(fixture.recorder.isRunning, isTrue);
  });

  testWidgets('a tap beside the sheet never ends the workout', (tester) async {
    final fixture = await _pump(tester, liveModesScene('11-end-workout'));

    await tester.tapAt(const Offset(180, 100));
    await tester.pumpAndSettle();

    expect(find.text('End badminton?'), findsNothing);
    expect(fixture.recorder.isRunning, isTrue);
  });

  testWidgets('End workout ends it', (tester) async {
    final opened = <String>[];
    final fixture = LiveModesFixture.create(openSummary: opened.add);
    await _pump(tester, LiveModesScene(fixture));

    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End workout'));
    await tester.pumpAndSettle();

    expect(fixture.recorder.session?.state, WorkoutSessionState.finished);
    expect(opened, [fixture.recorder.clientId]);
  });

  testWidgets('Pause and Resume swap', (tester) async {
    final fixture = await _pump(tester, liveModesScene('10-free'));

    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('PAUSED'), findsOneWidget);
    expect(fixture.recorder.session?.state, WorkoutSessionState.paused);

    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(find.text('REC'), findsOneWidget);
    expect(fixture.recorder.session?.state, WorkoutSessionState.recording);
  });

  testWidgets('a workout the server does not have says so, paused too', (
    tester,
  ) async {
    final fixture = LiveModesFixture.create(uploadFails: true);
    await _pump(tester, LiveModesScene(fixture));
    expect(find.text('Not saved yet'), findsOneWidget);

    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('PAUSED'), findsOneWidget);
    expect(find.text('Not saved yet'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text("Can't reach the server"), findsOneWidget);

    fixture.offline.value = true;
    await tester.pumpAndSettle();
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Not saved yet'), findsNothing);
  });

  testWidgets('a connected strap with no readings is not called away', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveModesScene(LiveModesFixture.create(phase: LiveHrPhase.stale)),
    );

    expect(find.text('No heart rate'), findsWidgets);
    expect(find.text('No readings from your strap'), findsOneWidget);
    expect(find.text('Strap not connected'), findsNothing);
  });

  testWidgets('a near-flat heart line keeps its measured range', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveModesScene(
        LiveModesFixture.create(
          samples: const [
            LiveHrSample(bpm: 120),
            LiveHrSample(bpm: 121),
            LiveHrSample(bpm: 120),
          ],
        ),
      ),
    );

    expect(find.text('Min 120 \u00b7 Max 121'), findsOneWidget);
  });

  for (final width in [320.0, 360.0]) {
    for (final scene in ['10-free', '07-strap-away', '11-end-workout']) {
      testWidgets('double-size text fits at $width: $scene', (tester) async {
        await _pump(
          tester,
          liveModesScene(scene),
          size: Size(width, 760),
          textScale: 2,
        );

        expect(tester.takeException(), isNull);
        final action = find.text(
          scene == '11-end-workout' ? 'Keep going' : 'Stop',
        );
        await tester.ensureVisible(action);
        expect(action.hitTestable(), findsOneWidget);
      });
    }
  }

  testWidgets('the clock moves every second', (tester) async {
    final fixture = await _pump(tester, liveModesScene('10-free'));

    fixture.clock.advance(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('32:11'), findsOneWidget);
  });
}
