// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_ruler.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../workouts_ready_support.dart';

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
        child: themeWithoutMaterial(mode, TdDayState.on, const ReadyView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Future<void> _tapRuler(WidgetTester tester, {required bool right}) async {
  final ruler = find.byType(ReadyRuler);
  final center = tester.getCenter(ruler);
  final width = tester.getSize(ruler).width;
  await tester.tapAt(center + Offset(right ? width / 4 : -width / 4, 0));
  await tester.pump();
}

void main() {
  setUpAll(() async {
    registerReadyFallbacks();
    await loadOpenPencilFonts();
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
      expect(find.text('Edit'), findsOneWidget);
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

    testWidgets('a strength plan draws the set frame', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.strength(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.strengthPlan);
      expect(find.text('PLAN'), findsOneWidget);
      expect(find.text('sets'), findsOneWidget);
      expect(find.text('Ends near 18:50'), findsOneWidget);
      expect(find.text('Sets'), findsOneWidget);
      expect(find.text('38:20'), findsOneWidget);
      expect(find.text('Rest between sets'), findsOneWidget);
      expect(find.text('Track sets'), findsOneWidget);
      expect(find.text('Log reps and weight'), findsOneWidget);
      expect(find.text('End rest early'), findsOneWidget);
      expect(find.text('Start strength'), findsOneWidget);
    });

    testWidgets('a timed HIIT setup draws the preset frame', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.hiitTimed(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.hiitTimed);
      expect(find.text('TIMED'), findsOneWidget);
      expect(find.text('rounds'), findsOneWidget);
      expect(find.text('Tabata'), findsOneWidget);
      expect(find.text('20 s on, 10 s off \u00b7 4 min'), findsOneWidget);
      expect(find.text('Work'), findsOneWidget);
      expect(find.text('Warm up first'), findsOneWidget);
      expect(find.text('171'), findsOneWidget);
      expect(find.text('96'), findsOneWidget);
      expect(find.text('Start HIIT'), findsOneWidget);
    });

    testWidgets('a game setup draws the period frame', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.game(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.gamePeriods);
      expect(find.text('PERIODS'), findsOneWidget);
      expect(find.text('\u00d7 45 min'), findsOneWidget);
      expect(find.text('Strap buzzes each half and break'), findsOneWidget);
      expect(find.text('Halves'), findsOneWidget);
      expect(find.text('Quarters'), findsOneWidget);
      expect(find.text('Each half'), findsOneWidget);
      expect(find.text('Break'), findsOneWidget);
      expect(find.text('phone can stay in your bag'), findsOneWidget);
      expect(find.text('Start football'), findsOneWidget);
      expect(find.text('LAST TIME'), findsNothing);
    });

    testWidgets('an indoor run draws the GPS off frame', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.indoor(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.indoorOutdoorOff);
      expect(find.text('Distance from your steps'), findsOneWidget);
      expect(find.text('Treadmill \u00b7 no route'), findsOneWidget);
      expect(find.text('treadmill today'), findsOneWidget);
      expect(find.text('Start treadmill run'), findsOneWidget);
      expect(find.text('Outdoor'), findsOneWidget);
    });

    testWidgets('a no goal run draws all six last time figures', (
      tester,
    ) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.noGoal(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.lastTimeFigures);
      expect(find.text('NO GOAL'), findsOneWidget);
      expect(find.text('Just run'), findsOneWidget);
      expect(find.text('counts up'), findsOneWidget);
      expect(find.text('Ends when you stop it'), findsOneWidget);
      expect(find.text('Mon 30 Nov'), findsOneWidget);
      expect(find.text('Avg pace'), findsOneWidget);
      expect(find.text('6:08'), findsOneWidget);
      expect(find.text('412'), findsOneWidget);
      expect(find.text('beat monday?'), findsOneWidget);
      expect(find.text('Start run'), findsOneWidget);
    });

    testWidgets('a mind and body setup draws the soft buzz frame', (
      tester,
    ) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.mind(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.mindAndBody);
      expect(find.text('TIME GOAL'), findsOneWidget);
      expect(find.text('min'), findsOneWidget);
      expect(find.text('One soft buzz at the end'), findsOneWidget);
      expect(find.text('Ends about 19:50'), findsOneWidget);
      expect(find.text('Quiet strap'), findsOneWidget);
      expect(find.text('Only the end buzz'), findsOneWidget);
      expect(find.text('breathe slow'), findsOneWidget);
      expect(find.text('Start yoga'), findsOneWidget);
    });

    testWidgets('an every minute HIIT setup draws the round clock', (
      tester,
    ) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.hiitEveryMinute(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.hiitEveryMinute);
      expect(find.text('EVERY MINUTE'), findsOneWidget);
      expect(find.text('rounds'), findsOneWidget);
      expect(find.text('A new round every 1:00'), findsOneWidget);
      expect(find.text('Round every'), findsOneWidget);
      expect(find.text('168'), findsOneWidget);
      expect(find.text('121'), findsOneWidget);
      expect(find.text('Start HIIT'), findsOneWidget);
    });

    testWidgets('a missing strap draws the connect strip', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.strapNotConnected(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.strapNotConnected);
      expect(find.text('Strap not connected'), findsOneWidget);
      expect(find.text('Heart rate fills in after sync'), findsOneWidget);
      expect(find.text('Connect'), findsOneWidget);
      expect(find.text('No strap'), findsOneWidget);
      expect(find.text('Start anyway'), findsOneWidget);
    });

    testWidgets('loading plans draws the skeleton frame', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.loading(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.loadingSavedPlans);
      expect(find.text('DISTANCE GOAL'), findsOneWidget);
      expect(find.text('loading plans'), findsOneWidget);
      expect(find.text('LAST TIME'), findsOneWidget);
      expect(find.text('5.0'), findsNothing);
    });

    testWidgets('a failed load draws the error strip and no goal', (
      tester,
    ) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.error(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.error);
      expect(find.text("Plans didn't load"), findsOneWidget);
      expect(find.text('Start with no goal'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('NO GOAL'), findsOneWidget);
      expect(find.text('Just run'), findsOneWidget);
      expect(find.text('not loaded'), findsOneWidget);
      expect(find.text('Start run'), findsOneWidget);
    });

    testWidgets('location off draws the turn on strip', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.locationOff(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.locationOff);
      expect(find.text('Location is off'), findsNWidgets(2));
      expect(find.text('No route or GPS distance'), findsOneWidget);
      expect(find.text('Turn on'), findsOneWidget);
      expect(find.text('Start run'), findsOneWidget);
    });

    testWidgets('an offline screen draws the saved copy strip', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.offline(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.offline);
      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Plans saved on this phone'), findsOneWidget);
      expect(find.text('DISTANCE GOAL'), findsOneWidget);
      expect(find.text('Start run'), findsOneWidget);
    });

    testWidgets('the save sheet draws the plan summary and name', (
      tester,
    ) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.saveSheet(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.saveIntervalsSheet);
      expect(find.text('Save intervals'), findsOneWidget);
      expect(
        DefaultTextStyle.of(
          tester.element(find.text('Save intervals')),
        ).style.decoration,
        anyOf(isNull, TextDecoration.none),
      );
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Track 400s'), findsOneWidget);
      expect(find.text('6 \u00d7 400 m \u00b7 90 s rest'), findsOneWidget);
      expect(find.text('Save'), findsNWidgets(2));
    });

    testWidgets('saving the plan draws the saving button', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.savingIntervals(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.savingIntervals);
      expect(find.text('Saving'), findsOneWidget);
      expect(find.text('Track 400s'), findsOneWidget);
    });

    testWidgets('a saved plan draws the toast', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.intervalsSaved(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.intervalsSaved);
      expect(find.text('Intervals saved'), findsOneWidget);
      expect(find.text('Track 400s'), findsOneWidget);
      expect(find.text('3 of 10'), findsOneWidget);
      expect(find.text('Start intervals'), findsOneWidget);
    });

    testWidgets('a failed save keeps the sheet open for a retry', (
      tester,
    ) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.saveFailed(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.saveFailed);
      expect(
        find.text('Not saved \u00b7 check your connection'),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Track 400s'), findsOneWidget);
    });

    testWidgets('a low strap battery draws the battery strip', (tester) async {
      final controller = await _pump(
        tester,
        ReadyScreenFixture.strapBatteryLow(),
        mode: mode,
      );

      expect(controller.state, ReadyPageState.strapBatteryLow);
      expect(find.text('Strap battery 18%'), findsOneWidget);
      expect(
        find.text('Charge it first or it may stop mid-workout.'),
        findsOneWidget,
      );
      expect(find.text('DISTANCE GOAL'), findsOneWidget);
      expect(find.text('monday took 42:18'), findsOneWidget);
      expect(find.text('Start run'), findsOneWidget);
    });

    testWidgets('a full plan list draws the limit line and disables Save', (
      tester,
    ) async {
      final fixture = ReadyScreenFixture.planLimit();
      final controller = await _pump(tester, fixture, mode: mode);

      expect(controller.state, ReadyPageState.planLimit);
      expect(
        find.text('You already have 10 saved plans. Delete one to save this.'),
        findsOneWidget,
      );
      expect(find.text('Track 400s'), findsOneWidget);
      expect(find.text('Save'), findsNWidgets(2));

      await tester.tap(find.text('Save').last);
      await tester.pumpAndSettle();

      expect(fixture.harness!.sentPlan, isNull);
      expect(controller.state, ReadyPageState.planLimit);
      expect(
        find.text('You already have 10 saved plans. Delete one to save this.'),
        findsOneWidget,
      );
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

  group('goal ruler editing', () {
    testWidgets('the distance ruler steps the goal and Start saves it', (
      tester,
    ) async {
      final fixture = ReadyScreenFixture.distance();
      final controller = await _pump(tester, fixture);
      expect(controller.distanceM, 5000);

      await _tapRuler(tester, right: true);
      expect(controller.distanceM, 5250);
      await _tapRuler(tester, right: false);
      expect(controller.distanceM, 5000);
      await _tapRuler(tester, right: true);

      await controller.start();
      expect(fixture.harness!.savedSetup!.distanceM, 5250);
    });

    testWidgets('the time ruler steps the goal and Start saves it', (
      tester,
    ) async {
      final fixture = ReadyScreenFixture.time();
      final controller = await _pump(tester, fixture);
      expect(controller.timeMinutes, 30);

      await _tapRuler(tester, right: true);
      expect(controller.timeMinutes, 35);

      await controller.start();
      expect(fixture.harness!.savedSetup!.timeSec, 2100);
    });

    testWidgets('the mind ruler steps the goal and Start saves it', (
      tester,
    ) async {
      final fixture = ReadyScreenFixture.mind();
      final controller = await _pump(tester, fixture);
      expect(controller.mindMinutes, 20);

      await _tapRuler(tester, right: false);
      expect(controller.mindMinutes, 15);

      await controller.start();
      expect(fixture.harness!.savedSetup!.mindTimeSec, 900);
    });
  });

  testWidgets('goal heroes draw no pencil', (tester) async {
    final fixtures = [
      ReadyScreenFixture.distance(),
      ReadyScreenFixture.time(),
      ReadyScreenFixture.zone(),
      ReadyScreenFixture.intervals(),
      ReadyScreenFixture.strength(),
      ReadyScreenFixture.hiitTimed(),
      ReadyScreenFixture.hiitEveryMinute(),
      ReadyScreenFixture.game(),
      ReadyScreenFixture.mind(),
    ];
    for (final fixture in fixtures) {
      await _pump(tester, fixture);
      expect(find.byIcon(TdIcons.pencil), findsNothing);
      resetGetx();
    }
  });
}
