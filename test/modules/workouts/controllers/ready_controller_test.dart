import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/models/workout_setup.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';

import '../../../support/haptics_support.dart';
import '../support/ready_fixture.dart';

Future<ReadyController> _loaded(
  ReadyHarness harness, {
  String sportId = 'run',
}) async {
  final controller = harness.controller(sport: sportById(sportId));
  await controller.load();
  return controller;
}

ConnectivityState _offline() =>
    ConnectivityState()..markSavedCopy(DateTime.utc(2026, 12, 11, 5));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(registerReadyFallbacks);

  group('page state', () {
    test('every sport opens on the free frame', () async {
      for (final sport in sportCatalog) {
        final controller = await _loaded(ReadyHarness(), sportId: sport.id);
        expect(controller.state, ReadyPageState.free, reason: sport.id);
      }
    });

    test('loading until the last workout is read', () async {
      final gate = Completer<List<ActivityMetric>>();
      final controller = ReadyHarness(activitiesGate: gate).controller();
      final loading = controller.load();
      await pumpEventQueue();
      expect(controller.state, ReadyPageState.loading);

      gate.complete(const []);
      await loading;
      expect(controller.state, ReadyPageState.free);
    });

    test('live heart rate starts again once a sync gives the strap back', () async {
      final harness = ReadyHarness(live: const LiveHrState());
      final controller = Get.put(harness.controller());
      await pumpEventQueue();
      clearInteractions(harness.liveHr);

      // Its own failed start must not start it again.
      for (final next in const [
        BandSessionSnapshot(liveHr: true),
        BandSessionSnapshot(),
        BandSessionSnapshot(activeOp: BandSessionOp.sync),
      ]) {
        harness.snapshot.value = next;
      }
      await pumpEventQueue();
      verifyNever(harness.liveHr.startMonitoring);

      harness.snapshot.value = const BandSessionSnapshot();
      await pumpEventQueue();
      verify(harness.liveHr.startMonitoring).called(1);
      expect(controller.isClosed, isFalse);
    });

    test('error, location, offline, strap and battery rank in order', () async {
      Future<ReadyPageState> state({
        bool error = false,
        bool offline = false,
        bool location = false,
        bool strap = false,
      }) async => (await _loaded(
        ReadyHarness(
          activitiesFail: error,
          connectivity: offline ? _offline() : null,
          locationAllowed: !location,
          live: strap
              ? const LiveHrState()
              : const LiveHrState(phase: LiveHrPhase.fresh, bpm: 64),
          battery: 18,
        ),
      )).state;

      expect(
        await state(error: true, offline: true, location: true, strap: true),
        ReadyPageState.error,
      );
      // Location off can be fixed from here, so it is not hidden by offline.
      expect(
        await state(offline: true, location: true, strap: true),
        ReadyPageState.locationOff,
      );
      expect(
        await state(offline: true, strap: true),
        ReadyPageState.offline,
      );
      expect(await state(strap: true), ReadyPageState.strapNotConnected);
      expect(await state(), ReadyPageState.strapBatteryLow);
    });

    test('Retry reads the last workout again', () async {
      final harness = ReadyHarness(activitiesFail: true);
      final controller = await _loaded(harness);
      expect(controller.lastTimeStatus.value, LoadStatus.failed);

      harness.activitiesFail = false;
      await controller.loadLastTime();

      expect(controller.state, ReadyPageState.free);
    });
  });

  group('last time', () {
    test('picks the newest same-sport workout of the last 30 days', () async {
      final controller = await _loaded(
        ReadyHarness(
          activities: [
            readyWorkout(
              sportId: 'run',
              startedAt: DateTime.utc(2026, 11, 20, 5),
              durationSec: 2400,
              distanceM: 6500,
            ),
            readyWorkout(
              sportId: 'run',
              startedAt: DateTime.utc(2026, 12, 7, 5),
              durationSec: 2538,
              distanceM: 6900,
              avgHr: 148,
              maxHr: 176,
              calories: 412,
            ),
            readyWorkout(
              sportId: 'walk',
              startedAt: DateTime.utc(2026, 12, 10, 5),
              distanceM: 4000,
            ),
          ],
        ),
      );

      expect(controller.lastDurationSec, 2538);
      expect(controller.lastDistanceM, 6900);
      expect(controller.lastAverageBpm, 148);
      expect(controller.lastPeakBpm, 176);
      expect(controller.lastCalories, 412);
      expect(controller.lastPaceSecPerKm, 368);
    });

    test('the date follows the IST calendar', () async {
      final controller = await _loaded(
        ReadyHarness(
          activities: [
            readyWorkout(
              sportId: 'run',
              startedAt: DateTime.utc(2026, 12, 6, 20),
              dayKey: '2026-12-07',
            ),
          ],
        ),
      );

      expect(ReadyCopy.dateLabel(controller.lastStartedAt!), 'Mon 7 Dec');
      expect(ReadyCopy.beatWeekday(controller.lastStartedAt!), 'beat monday?');
    });

    test('the 30 days include today and today minus 29', () async {
      final controller = await _loaded(
        ReadyHarness(
          activities: [
            readyWorkout(
              sportId: 'run',
              startedAt: DateTime.utc(2026, 11, 11, 5),
              durationSec: 111,
            ),
          ],
        ),
      );
      expect(controller.lastDurationSec, isNull);

      final edge = await _loaded(
        ReadyHarness(
          activities: [
            readyWorkout(
              sportId: 'run',
              startedAt: DateTime.utc(2026, 11, 12, 5),
              durationSec: 999,
            ),
          ],
        ),
      );
      expect(edge.lastDurationSec, 999);
    });

    test('only a sport that covers ground shows distance and pace', () async {
      final run = await _loaded(ReadyHarness());
      expect(run.lastTimeFigures, LastTimeFigure.values);

      final badminton = await _loaded(ReadyHarness(), sportId: 'badminton');
      expect(badminton.lastTimeFigures, const [
        LastTimeFigure.time,
        LastTimeFigure.averageBpm,
        LastTimeFigure.peakBpm,
      ]);
    });
  });

  group('Outdoor and location', () {
    test('opens on the saved choice', () async {
      final controller = await _loaded(
        ReadyHarness(storedSetup: const WorkoutSetup(outdoor: false)),
      );
      expect(controller.setup.value.outdoor, isFalse);
    });

    test('a setup that cannot be read opens on the default', () async {
      final harness = ReadyHarness();
      when(() => harness.storage.read(any())).thenThrow(StateError('storage'));

      final controller = await _loaded(harness);

      expect(controller.setup.value.outdoor, isTrue);
      expect(controller.state, ReadyPageState.free);
    });

    testWidgets('starting asks for location only while it is missing', (
      tester,
    ) async {
      for (final allowed in [false, true]) {
        await tester.pumpWidget(
          GetMaterialApp(
            key: ValueKey(allowed),
            home: const SizedBox(),
            getPages: [
              GetPage<void>(
                name: Routes.liveFor(SportFamily.distance),
                page: () => const SizedBox(),
              ),
            ],
          ),
        );
        final harness = ReadyHarness(locationAllowed: allowed);
        final controller = await _loaded(harness);

        await controller.beginWorkout();
        await tester.pumpAndSettle();

        expect(harness.routeAsks, allowed ? 0 : 1);
        await harness.recorder.stop();
        Get.reset();
      }
    });

    test('turn on asks for the permission and clears the strip', () async {
      final controller = await _loaded(ReadyHarness(locationAllowed: false));
      expect(controller.state, ReadyPageState.locationOff);

      await controller.requestLocation();

      expect(controller.locationGranted.value, isTrue);
      expect(controller.state, ReadyPageState.free);
    });

    test('Outdoor off clears the strip and on checks again', () async {
      final controller = await _loaded(ReadyHarness(locationAllowed: false));

      await controller.toggleOutdoor();
      expect(controller.state, ReadyPageState.free);

      await controller.toggleOutdoor();
      expect(controller.state, ReadyPageState.locationOff);
    });

    test('a sport without a route never needs location', () async {
      final controller = await _loaded(
        ReadyHarness(locationAllowed: false),
        sportId: 'badminton',
      );
      expect(controller.state, ReadyPageState.free);
    });
  });

  group('strap', () {
    test('20 percent and not charging is low, 21 is not', () async {
      final low = await _loaded(ReadyHarness(battery: 20));
      expect(low.state, ReadyPageState.strapBatteryLow);

      final fine = await _loaded(ReadyHarness(battery: 21));
      expect(fine.state, ReadyPageState.free);
    });

    test('charging or full hides the low battery strip', () async {
      for (final charge in [StrapChargeState.charging, StrapChargeState.full]) {
        final controller = await _loaded(
          ReadyHarness(
            battery: 20,
            batteryStatus: readyBatteryStatus(level: 20, chargeState: charge),
          ),
        );
        expect(controller.state, ReadyPageState.free, reason: charge.name);
      }
    });

    test('the strap status wins over the saved level', () async {
      final controller = await _loaded(
        ReadyHarness(battery: 84, batteryStatus: readyBatteryStatus(level: 18)),
      );
      expect(controller.batteryPercent.value, 18);
      expect(controller.state, ReadyPageState.strapBatteryLow);
    });

    test('the header shows bpm only while fresh', () async {
      final fresh = await _loaded(ReadyHarness());
      expect(fresh.bpm, 64);
      expect(fresh.batteryPercent.value, 84);

      final stale = await _loaded(
        ReadyHarness(live: const LiveHrState(phase: LiveHrPhase.stale, bpm: 64)),
      );
      expect(stale.bpm, isNull);
      expect(stale.strapConnected, isTrue);
    });
  });

  group('buzz above', () {
    test('is off by default and saves 160 for this sport on Done', () async {
      final harness = ReadyHarness();
      final controller = await _loaded(harness);
      expect(controller.setup.value.buzzAbove, isNull);

      controller.openBuzzSheet();
      expect(controller.buzzOn.value, isFalse);
      expect(controller.buzzBpm.value, 160);
      controller.setBuzzOn(true);
      await controller.saveBuzz();

      expect(controller.buzzSheetOpen.value, isFalse);
      expect(harness.savedSetup?.buzzAbove, 160);
      verify(() => harness.storage.save('run', any())).called(1);
    });

    test('holds at 100 and 220', () async {
      final controller = await _loaded(ReadyHarness());
      controller.openBuzzSheet();

      controller.stepBuzz(-100);
      expect(controller.buzzBpm.value, 100);
      controller.stepBuzz(-1);
      expect(controller.buzzBpm.value, 100);

      controller.stepBuzz(100);
      expect(controller.buzzBpm.value, 220);
      controller.stepBuzz(1);
      expect(controller.buzzBpm.value, 220);
    });

    test('Outdoor keeps it, and off again remembers the last value', () async {
      final harness = ReadyHarness(
        storedSetup: const WorkoutSetup(outdoor: true, buzzAbove: 175),
      );
      final controller = await _loaded(harness);

      await controller.toggleOutdoor();
      expect(controller.setup.value.buzzAbove, 175);

      controller.openBuzzSheet();
      controller.setBuzzOn(false);
      await controller.saveBuzz();
      expect(harness.savedSetup?.buzzAbove, isNull);
      expect(harness.savedSetup?.outdoor, isFalse);

      controller.openBuzzSheet();
      expect(controller.buzzBpm.value, 175);
    });

    test('a failed save keeps the old value and says so', () async {
      final harness = ReadyHarness(
        storedSetup: const WorkoutSetup(buzzAbove: 150),
      );
      final controller = await _loaded(harness);
      when(
        () => harness.storage.save(any(), any()),
      ).thenThrow(StateError('disk'));

      controller.openBuzzSheet();
      controller.stepBuzz(1);
      await controller.saveBuzz();

      expect(controller.setup.value.buzzAbove, 150);
      expect(controller.buzzSaveFailed.value, isTrue);
      expect(controller.buzzSheetOpen.value, isTrue);
    });

    test('a second Done while one saves is ignored', () async {
      final harness = ReadyHarness();
      final controller = await _loaded(harness);
      final gate = Completer<void>();
      when(
        () => harness.storage.save(any(), any()),
      ).thenAnswer((_) => gate.future);

      controller.openBuzzSheet();
      controller.setBuzzOn(true);
      final first = controller.saveBuzz();
      await controller.saveBuzz();
      gate.complete();
      await first;

      verify(() => harness.storage.save(any(), any())).called(1);
    });

    test('cannot be set before the saved setup is read', () {
      final controller = ReadyHarness().controller();

      controller.openBuzzSheet();

      expect(controller.buzzSheetOpen.value, isFalse);
    });
  });

  group('start feedback', () {
    Future<void> openApp(WidgetTester tester) => tester.pumpWidget(
      GetMaterialApp(
        home: const SizedBox(),
        getPages: [
          GetPage<void>(
            name: Routes.liveFor(SportFamily.distance),
            page: () => const SizedBox(),
          ),
        ],
      ),
    );

    testWidgets('a new workout is felt once and joining it is not', (
      tester,
    ) async {
      final felt = recordHaptics();
      await openApp(tester);
      final harness = ReadyHarness();
      final controller = await _loaded(harness);

      await controller.beginWorkout();
      await tester.pumpAndSettle();
      expect(harness.recorder.isRunning, isTrue);
      expect(felt, [actionTick]);

      await controller.beginWorkout();
      await tester.pumpAndSettle();
      expect(felt, [actionTick]);

      await harness.recorder.stop();
      Get.reset();
    });

    testWidgets('replacing a workout is felt for the start only', (
      tester,
    ) async {
      final felt = recordHaptics();
      await openApp(tester);
      final harness = ReadyHarness();
      final controller = await _loaded(harness);
      await harness.recorder.start('walk');

      await controller.endRunningAndBegin();
      await tester.pumpAndSettle();

      expect(harness.recorder.session?.sportId, 'run');
      expect(felt, [actionTick]);
      await harness.recorder.stop();
      Get.reset();
    });
  });

  group('closing', () {
    test('without a workout it lets the strap go', () async {
      final harness = ReadyHarness();
      final controller = await _loaded(harness);

      controller.onClose();

      verify(() => harness.liveHr.stopMonitoring()).called(1);
    });

    test('during a workout it keeps the strap heart rate', () async {
      final harness = ReadyHarness();
      final controller = await _loaded(harness, sportId: 'badminton');
      await harness.recorder.start('badminton');

      controller.onClose();

      verifyNever(() => harness.liveHr.stopMonitoring());
    });
  });
}
