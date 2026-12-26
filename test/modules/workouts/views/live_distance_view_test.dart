// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/workout_setup.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/display_prefs.dart';
import '../../../support/getx_test_helpers.dart';
import '../live_distance_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  LiveDistanceFixture fixture, {
  Future<void> Function(LiveDistanceFixture fixture)? setup,
  Size size = const Size(360, 760),
  double textScale = 1,
}) async {
  fixture.put();
  await fixture.controller.load();
  if (setup != null) {
    await setup(fixture);
  }
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: size,
        child: themeWithoutMaterial(
          TdMode.light,
          TdDayState.on,
          const LiveDistanceView(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    registerFallbackValue(liveFallbackSession());
    await loadOpenPencilFonts();
  });
  tearDown(resetGetx);

  testWidgets('the recording frame draws the pace, average and route hint', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(fixture: recordingFixture(stillSinceSec: 2)),
    );

    expect(find.text('Run'), findsOneWidget);
    expect(find.text('REC'), findsOneWidget);
    expect(find.text('PACE NOW'), findsOneWidget);
    expect(find.text('5:42'), findsOneWidget);
    expect(find.text('/km'), findsOneWidget);
    expect(find.text('AVG 5:41 /KM'), findsOneWidget);
    expect(find.text('DISTANCE'), findsOneWidget);
    expect(find.text('4.32 km'), findsOneWidget);
    expect(find.text('24:36'), findsOneWidget);
    expect(find.text('Route'), findsOneWidget);
    expect(find.text('GPS from your phone'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the paused frame counts the pause and shows the drop', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(),
      setup: (fixture) async {
        await fixture.controller.pause();
        fixture.live.value = LiveHrState(
          phase: LiveHrPhase.fresh,
          bpm: 118,
          sampledAt: fixture.clock.now,
        );
        fixture.clock.advance(const Duration(seconds: 84));
      },
    );

    expect(find.text('PAUSED'), findsOneWidget);
    expect(find.text('PAUSED FOR'), findsOneWidget);
    expect(find.text('1:24'), findsOneWidget);
    expect(find.text('24:36'), findsOneWidget);
    expect(find.text('KEPT OUT OF AVERAGES'), findsOneWidget);
    expect(find.text('118 · down 34'), findsOneWidget);
    expect(find.text('breathe'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('PACE NOW'), findsNothing);
  });

  testWidgets('the pause clock moves with no sensor update', (tester) async {
    final fixture = LiveDistanceFixture.create();
    await _pump(
      tester,
      fixture,
      setup: (fixture) => fixture.controller.pause(),
    );
    expect(find.text('0:00'), findsOneWidget);

    fixture.clock.advance(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('0:01'), findsOneWidget);
  });

  testWidgets('a clock past an hour stays inside the card', (tester) async {
    final fixture = LiveDistanceFixture.create();
    await _pump(
      tester,
      fixture,
      setup: (fixture) => fixture.controller.pause(),
    );

    fixture.clock.advance(const Duration(hours: 1, minutes: 24, seconds: 38));
    await tester.pump(const Duration(seconds: 1));

    final clock = find.text('1:24:38');
    expect(tester.getTopRight(clock).dx, lessThanOrEqualTo(360 - 32));
  });

  testWidgets('miles convert the pace, average and distance', (tester) async {
    await chooseDisplayPrefs(units: 'imperial');
    await _pump(
      tester,
      LiveDistanceFixture.create(fixture: recordingFixture(stillSinceSec: 2)),
    );

    expect(find.text('9:10'), findsOneWidget);
    expect(find.text('/mi'), findsOneWidget);
    expect(find.text('AVG 9:09 /MI'), findsOneWidget);
    expect(find.text('2.68 mi'), findsOneWidget);
  });

  testWidgets('the resume button returns to the recording frame', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(fixture: recordingFixture(stillSinceSec: 60)),
      setup: (fixture) async {
        await fixture.controller.pause();
      },
    );

    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();

    expect(find.text('PACE NOW'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
  });

  testWidgets('one tap on Stop asks, and Keep going goes on', (tester) async {
    final fixture = LiveDistanceFixture.create();
    await _pump(tester, fixture);

    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(find.text('End run?'), findsOneWidget);
    expect(find.text('24:36 so far, still recording'), findsOneWidget);
    expect(fixture.recorder.isRunning, isTrue);

    await tester.tap(find.text('Keep going'));
    await tester.pumpAndSettle();
    expect(find.text('End run?'), findsNothing);
    expect(fixture.recorder.isRunning, isTrue);
  });

  testWidgets('End workout ends the run', (tester) async {
    final opened = <String>[];
    final fixture = LiveDistanceFixture.create(openSummary: opened.add);
    await _pump(tester, fixture);

    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End workout'));
    await tester.pumpAndSettle();

    expect(fixture.recorder.isRunning, isFalse);
    expect(opened, [fixture.recorder.clientId]);
  });

  testWidgets('a weak fix draws the banner and the steps estimate', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(fixture: recordingFixture(accuracyM: 48)),
    );

    expect(find.text('GPS signal weak'), findsOneWidget);
    expect(find.text('Distance from steps for now'), findsOneWidget);
    expect(find.text('PACE · ESTIMATED'), findsOneWidget);
    expect(find.text('FROM STEPS, ±10%'), findsOneWidget);
    expect(find.text('5:50'), findsOneWidget);
    expect(find.text('≈ 4.3 km'), findsOneWidget);
    expect(find.text('weak GPS'), findsOneWidget);
    expect(find.text('Route gap'), findsOneWidget);
  });

  testWidgets('the still sheet offers ending or keeping going', (tester) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(
        bpm: 96,
        clock: TestClock(DateTime.utc(2026, 12, 11, 2, 24, 2)),
      ),
    );

    expect(find.text('STANDING STILL'), findsOneWidget);
    expect(find.text('Looks like you stopped'), findsOneWidget);
    expect(find.text('STILL FOR'), findsOneWidget);
    expect(find.text('8:02'), findsOneWidget);
    expect(find.text('End at 07:46'), findsOneWidget);
    expect(
      DefaultTextStyle.of(
        tester.element(find.text('Looks like you stopped')),
      ).style.decoration,
      anyOf(isNull, TextDecoration.none),
    );
    expect(find.text('Keep going'), findsOneWidget);
  });

  testWidgets('keeping going dismisses the still sheet', (tester) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(
        bpm: 96,
        clock: TestClock(DateTime.utc(2026, 12, 11, 2, 24, 2)),
      ),
    );

    await tester.tap(find.text('Keep going'));
    await tester.pumpAndSettle();

    expect(find.text('Looks like you stopped'), findsNothing);
    expect(find.text('No pace'), findsOneWidget);
  });

  testWidgets('Stop during the still question asks the end question alone', (
    tester,
  ) async {
    final fixture = LiveDistanceFixture.create(
      openSummary: (_) {},
      bpm: 96,
      clock: TestClock(DateTime.utc(2026, 12, 11, 2, 24, 2)),
    );
    await _pump(tester, fixture);
    expect(find.text('Looks like you stopped'), findsOneWidget);

    fixture.controller.askEnd();
    await tester.pump();
    expect(find.text('End run?'), findsOneWidget);
    expect(find.text('Looks like you stopped'), findsNothing);
    expect(find.text('Keep going'), findsOneWidget);

    await tester.tap(find.text('End workout'));
    await tester.pumpAndSettle();
    expect(find.text('End run?'), findsNothing);
    expect(fixture.recorder.isRunning, isFalse);
  });

  testWidgets('the finding frame waits for GPS and promises nothing', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(
        fixture: recordingFixture(finding: true),
        bpm: 141,
      ),
    );

    expect(find.text('STARTING'), findsOneWidget);
    expect(find.text('TIME'), findsOneWidget);
    expect(find.text('DISTANCE WAITS FOR GPS'), findsOneWidget);
    expect(find.text('FINDING GPS'), findsOneWidget);
    expect(find.text('Use steps'), findsNothing);
    expect(find.text('Phone near open sky'), findsOneWidget);
    expect(find.text('almost there'), findsNothing);
    expect(find.text('0:42'), findsWidgets);
  });

  testWidgets('the offline frame says the upload waits', (tester) async {
    await _pump(tester, LiveDistanceFixture.create(offline: true));

    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Offline · strap 84%'), findsOneWidget);
    expect(find.text('Saved on phone, uploads later'), findsOneWidget);
  });

  testWidgets('a failed upload draws the not saved strip', (tester) async {
    await _pump(tester, LiveDistanceFixture.create(uploadFails: true));

    expect(find.text('Not saved yet'), findsOneWidget);
    expect(find.text('Still recording'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('TIME'), findsOneWidget);
  });

  testWidgets('a paused workout still says it is not saved', (tester) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(uploadFails: true),
      setup: (fixture) => fixture.controller.pause(),
    );

    expect(find.text('PAUSED'), findsOneWidget);
    expect(find.text('Not saved yet'), findsOneWidget);
    expect(find.text('Still recording'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('no pace leads with the time until a pace is back', (
    tester,
  ) async {
    final fixture = LiveDistanceFixture.create();
    await _pump(tester, fixture);

    expect(find.text('TIME'), findsOneWidget);
    expect(find.text('24:36'), findsOneWidget);
    expect(find.text('No pace'), findsOneWidget);
    expect(find.text('4.32 km'), findsOneWidget);
    expect(find.text('AVG 5:41 /KM'), findsOneWidget);
    expect(find.text('/km'), findsNothing);
    expect(find.text('PACE NOW'), findsNothing);

    fixture.recorder.recording.value = fixture.recorder.current!.copyWith(
      stillSince: fixture.clock.now,
    );
    await tester.pump();

    expect(find.text('PACE NOW'), findsOneWidget);
    expect(find.text('5:42'), findsOneWidget);
    expect(find.text('No pace'), findsNothing);
  });

  testWidgets('a lost strap reading clears the chip and says so once', (
    tester,
  ) async {
    final fixture = LiveDistanceFixture.create();
    await _pump(tester, fixture);
    expect(find.textContaining('152'), findsOneWidget);

    fixture.live.value = LiveHrState(
      phase: LiveHrPhase.stale,
      bpm: 152,
      sampledAt: fixture.clock.now,
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('152'), findsNothing);
    expect(find.bySemanticsLabel('No heart rate'), findsOneWidget);
    expect(find.text('REC'), findsOneWidget);
  });

  for (final width in [320.0, 360.0]) {
    for (final (name, fixture, setup) in <(
      String,
      LiveDistanceFixture Function(),
      Future<void> Function(LiveDistanceFixture)?,
    )>[
      ('no pace', () => LiveDistanceFixture.create(), null),
      (
        'pace',
        () => LiveDistanceFixture.create(
          fixture: recordingFixture(stillSinceSec: 2),
        ),
        null,
      ),
      (
        'paused and unsaved',
        () => LiveDistanceFixture.create(uploadFails: true),
        (fixture) => fixture.controller.pause(),
      ),
      (
        'weak GPS',
        () => LiveDistanceFixture.create(
          fixture: recordingFixture(accuracyM: 48),
        ),
        null,
      ),
      (
        'finding GPS',
        () => LiveDistanceFixture.create(
          fixture: recordingFixture(finding: true),
        ),
        null,
      ),
      (
        'location off',
        () => LiveDistanceFixture.create(locationAllowed: false),
        null,
      ),
      (
        'open map',
        () => LiveDistanceFixture.create(),
        (fixture) async => fixture.controller.toggleMap(),
      ),
      (
        'stop sheet',
        () => LiveDistanceFixture.create(),
        (fixture) async => fixture.controller.askEnd(),
      ),
      ('still sheet', () => LiveDistanceFixture.create(bpm: 96), null),
    ]) {
      testWidgets('double-size text fits at $width: $name', (tester) async {
        await _pump(
          tester,
          fixture(),
          setup: setup,
          size: Size(width, 760),
          textScale: 2,
        );

        expect(tester.takeException(), isNull);
        final sheet = name.endsWith('sheet');
        final action = find.text(sheet ? 'Keep going' : 'Stop');
        await tester.ensureVisible(action);
        expect(action.hitTestable(), findsOneWidget);
      });
    }
  }

  testWidgets('the map view draws the route card and the panel', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(),
      setup: (fixture) async {
        fixture.controller.toggleMap();
      },
    );

    expect(find.text('Route only'), findsOneWidget);
    expect(find.text('Km'), findsOneWidget);
    // The pace is too old, so the hero has the time and the panel does not.
    expect(find.text('TIME'), findsOneWidget);
    expect(find.text('24:36'), findsOneWidget);
    expect(find.text('Time'), findsNothing);
    expect(find.text('No pace'), findsOneWidget);
    expect(find.text('4.32'), findsOneWidget);
    expect(find.text('Route'), findsNothing);
    expect(find.text('Stop'), findsOneWidget);
  });

  testWidgets('the map panel shows the time while the hero has a pace', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(fixture: recordingFixture(stillSinceSec: 2)),
      setup: (fixture) async => fixture.controller.toggleMap(),
    );

    expect(find.text('PACE NOW'), findsOneWidget);
    expect(find.text('Time'), findsOneWidget);
    expect(find.text('No pace'), findsNothing);
  });

  testWidgets('each live tile is read as one item', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, LiveDistanceFixture.create());

    expect(find.bySemanticsLabel('Avg HR\n148'), findsOneWidget);
    expect(find.bySemanticsLabel('No pace\n\u2014'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('location off draws the permission strip and the steps note', (
    tester,
  ) async {
    await _pump(tester, LiveDistanceFixture.create(locationAllowed: false));

    expect(find.text('Location is off'), findsOneWidget);
    expect(find.text('Distance from steps'), findsOneWidget);
    expect(find.text('Turn on'), findsOneWidget);
    expect(find.text("phone can't see you"), findsOneWidget);
    expect(find.text('Strap 84% · no location'), findsOneWidget);
  });

  testWidgets('the route opens while paused', (tester) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(),
      setup: (fixture) => fixture.controller.pause(),
    );

    await tester.tap(find.text('Route'));
    await tester.pumpAndSettle();

    expect(find.text('Route only'), findsOneWidget);
    // The painted route has nothing to recentre.
    expect(find.byIcon(TdIcons.locateFixed), findsNothing);
  });

  testWidgets('Outdoor off draws no route card', (tester) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(setup: const WorkoutSetup(outdoor: false)),
    );

    expect(find.text('GPS from your phone'), findsNothing);
  });

  testWidgets('a failed Retry says why', (tester) async {
    await _pump(tester, LiveDistanceFixture.create(uploadFails: true));
    expect(find.text('Still recording'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text("Can't reach the server"), findsOneWidget);
  });

  testWidgets('back closes the end question, not the page', (tester) async {
    final fixture = LiveDistanceFixture.create();
    await _pump(tester, fixture);
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(fixture.controller.endAsked.value, isTrue);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(fixture.controller.endAsked.value, isFalse);
    expect(find.byType(LiveDistanceView), findsOneWidget);
  });

  testWidgets('a refused strap says why there is no heart rate', (tester) async {
    final fixture = LiveDistanceFixture.create();
    await _pump(tester, fixture);

    fixture.live.value = const LiveHrState(errorMessage: 'Strap busy syncing');
    await tester.pumpAndSettle();

    expect(find.text('No heart rate'), findsOneWidget);
    expect(find.text('Strap busy syncing'), findsOneWidget);
    expect(find.textContaining('Strap 84%'), findsNothing);
  });
}
