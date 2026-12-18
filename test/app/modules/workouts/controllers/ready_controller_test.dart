import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/interval_plan.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/strap_battery_status.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_copy.dart';

import '../support/ready_fixture.dart';

ReadyController _controller(ReadyHarness harness, {Sport? sport}) =>
    harness.controller(sport: sport);

Future<ReadyController> _loaded(ReadyHarness harness, {Sport? sport}) async {
  final controller = _controller(harness, sport: sport);
  await controller.load();
  return controller;
}

Sport _sport(String id) => sportById(id)!;

WorkoutSetup _setupFor(String sportId, {WorkoutSetup? values}) =>
    values ?? WorkoutSetup.defaultsFor(_sport(sportId));

void main() {
  setUpAll(registerReadyFallbacks);

  group('page state', () {
    test('every OpenPencil state is reachable from its data', () async {
      final seen = <ReadyPageState>{};

      seen.add(_controller(ReadyHarness()).state);

      seen.add(
        (await _loaded(ReadyHarness(storedSetup: _setupFor('run')))).state,
      );
      seen.add(
        (await _loaded(
          ReadyHarness(storedSetup: _setupFor('rowing_machine')),
          sport: _sport('rowing_machine'),
        )).state,
      );
      seen.add(
        (await _loaded(
          ReadyHarness(
            storedSetup: _setupFor(
              'run',
              values: _setupFor('run').copyWith(goal: DistanceGoal.zone),
            ),
          ),
        )).state,
      );
      seen.add(
        (await _loaded(
          ReadyHarness(
            storedSetup: _setupFor(
              'run',
              values: _setupFor('run').copyWith(goal: DistanceGoal.intervals),
            ),
          ),
        )).state,
      );
      seen.add(
        (await _loaded(
          ReadyHarness(storedSetup: _setupFor('strength')),
          sport: _sport('strength'),
        )).state,
      );
      seen.add(
        (await _loaded(
          ReadyHarness(storedSetup: _setupFor('hiit')),
          sport: _sport('hiit'),
        )).state,
      );
      seen.add(
        (await _loaded(
          ReadyHarness(storedSetup: _setupFor('football')),
          sport: _sport('football'),
        )).state,
      );
      seen.add(
        (await _loaded(
          ReadyHarness(
            storedSetup: _setupFor(
              'run',
              values: _setupFor('run').copyWith(outdoor: false),
            ),
          ),
        )).state,
      );
      seen.add(
        (await _loaded(
          ReadyHarness(
            storedSetup: _setupFor(
              'run',
              values: _setupFor('run').copyWith(goal: DistanceGoal.none),
            ),
          ),
        )).state,
      );
      seen.add(
        (await _loaded(
          ReadyHarness(
            storedSetup: _setupFor('run'),
            live: const LiveHrState(),
          ),
        )).state,
      );
      seen.add(
        (await _loaded(
          ReadyHarness(
            storedSetup: _setupFor('run'),
            plansFail: true,
            activitiesFail: true,
          ),
        )).state,
      );
      seen.add(
        (await _loaded(
          ReadyHarness(storedSetup: _setupFor('run'), locationAllowed: false),
        )).state,
      );
      seen.add(
        (await _loaded(
          ReadyHarness(
            storedSetup: _setupFor('run'),
            connectivity: ConnectivityState()
              ..markSavedCopy(DateTime.utc(2026, 12, 11, 5)),
          ),
        )).state,
      );
      seen.add(
        (await _loaded(
          ReadyHarness(storedSetup: _setupFor('yoga')),
          sport: _sport('yoga'),
        )).state,
      );
      seen.add(
        (await _loaded(
          ReadyHarness(
            storedSetup: _setupFor(
              'hiit',
              values: _setupFor('hiit').copyWith(
                hiitMode: HiitMode.everyMinute,
                hiitRounds: 10,
                hiitWorkSec: 60,
                hiitRestSec: 0,
              ),
            ),
          ),
          sport: _sport('hiit'),
        )).state,
      );

      final lowBattery = await _loaded(
        ReadyHarness(storedSetup: _setupFor('run'), battery: 18),
      );
      seen.add(lowBattery.state);

      final intervals = _setupFor(
        'run',
        values: _setupFor('run').copyWith(goal: DistanceGoal.intervals),
      );
      final sheet = await _loaded(ReadyHarness(storedSetup: intervals));
      sheet.openSavePlan(name: 'Track 400s');
      seen.add(sheet.state);

      final atLimit = await _loaded(
        ReadyHarness(
          storedSetup: intervals,
          plans: [
            for (var index = 0; index < ReadyController.planLimit; index++)
              readyPlan(id: 'pln_$index', name: 'Plan $index'),
          ],
        ),
      );
      atLimit.openSavePlan(name: 'Track 400s');
      seen.add(atLimit.state);

      final savingHarness = ReadyHarness(
        storedSetup: intervals,
        saveGate: Completer<IntervalPlan>(),
      );
      final saving = await _loaded(savingHarness);
      saving.openSavePlan(name: 'Track 400s');
      final savingRun = saving.savePlan();
      seen.add(saving.state);
      savingHarness.saveGate!.complete(readyPlan(id: 'pln_new'));
      await savingRun;

      final saved = await _loaded(ReadyHarness(storedSetup: intervals));
      saved.openSavePlan(name: 'Track 400s');
      await saved.savePlan();
      seen.add(saved.state);

      final failedHarness = ReadyHarness(storedSetup: intervals);
      final failed = await _loaded(failedHarness);
      whenCallFails(failedHarness);
      failed.openSavePlan(name: 'Track 400s');
      await failed.savePlan();
      seen.add(failed.state);

      expect(seen, containsAll(ReadyPageState.values));
    });

    test('save flow outranks cards, location and the strap', () async {
      final setup = _setupFor(
        'run',
        values: _setupFor('run').copyWith(goal: DistanceGoal.intervals),
      );
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: setup,
          plansFail: true,
          activitiesFail: true,
          locationAllowed: false,
          live: const LiveHrState(),
        ),
      );

      controller.openSavePlan(name: 'Track 400s');
      expect(controller.state, ReadyPageState.saveIntervalsSheet);
    });

    test('offline outranks location and the strap but not error', () async {
      final connectivity = ConnectivityState()
        ..markSavedCopy(DateTime.utc(2026, 12, 11, 5));
      final offline = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          locationAllowed: false,
          live: const LiveHrState(),
          connectivity: connectivity,
        ),
      );
      expect(offline.state, ReadyPageState.offline);

      final error = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          plansFail: true,
          activitiesFail: true,
          connectivity: connectivity,
        ),
      );
      expect(error.state, ReadyPageState.error);
    });

    test('error outranks location and the strap', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          plansFail: true,
          activitiesFail: true,
          locationAllowed: false,
          live: const LiveHrState(),
        ),
      );

      expect(controller.state, ReadyPageState.error);
    });

    test('location off outranks a missing strap', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          locationAllowed: false,
          live: const LiveHrState(),
        ),
      );

      expect(controller.state, ReadyPageState.locationOff);
    });

    test('a plans-only failure keeps the base frame', () async {
      final controller = await _loaded(
        ReadyHarness(storedSetup: _setupFor('run'), plansFail: true),
      );

      expect(controller.plansStatus.value, LoadStatus.failed);
      expect(controller.lastTimeStatus.value, LoadStatus.ready);
      expect(controller.state, ReadyPageState.distanceGoal);
    });

    test('an activities-only failure keeps the base frame', () async {
      final controller = await _loaded(
        ReadyHarness(storedSetup: _setupFor('run'), activitiesFail: true),
      );

      expect(controller.lastTimeStatus.value, LoadStatus.failed);
      expect(controller.lastWorkout.value, isNull);
      expect(controller.state, ReadyPageState.distanceGoal);
    });
  });

  group('last time', () {
    test('picks the newest same-sport workout of the last 30 days', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          activities: [
            readyWorkout(
              sportId: 'run',
              startedAt: DateTime.utc(2026, 12, 7, 5),
              durationSec: 2538,
              distanceM: 6900,
              avgHr: 148,
              maxHr: 176,
              minHr: 60,
              calories: 412,
            ),
            readyWorkout(
              sportId: 'run',
              startedAt: DateTime.utc(2026, 11, 20, 5),
              durationSec: 2400,
              distanceM: 6500,
            ),
            readyWorkout(
              sportId: 'walk',
              startedAt: DateTime.utc(2026, 12, 10, 5),
              distanceM: 4000,
            ),
            readyWorkout(
              sportId: 'run',
              startedAt: DateTime.utc(2026, 10, 1, 5),
              distanceM: 5000,
              dayKey: '2026-10-01',
            ),
          ],
        ),
      );

      expect(controller.lastDurationSec, 2538);
      expect(controller.lastDistanceM, 6900);
      expect(controller.lastAverageBpm, 148);
      expect(controller.lastPeakBpm, 176);
      expect(controller.lastLowBpm, 60);
      expect(controller.lastCalories, 412);
      expect(ReadyCopy.weekday(controller.lastStartedAt!), 'Mon');
      expect(controller.lastPaceSecPerKm, 368);
    });

    test('the weekday follows the IST calendar', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          activities: [
            readyWorkout(
              sportId: 'run',
              startedAt: DateTime.utc(2026, 12, 6, 20),
              dayKey: '2026-12-06',
            ),
          ],
        ),
      );

      expect(ReadyCopy.weekday(controller.lastStartedAt!), 'Mon');
    });

    test('the 30 days include today and today minus 29', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          activities: [
            readyWorkout(
              sportId: 'run',
              startedAt: DateTime.utc(2026, 11, 12, 5),
              durationSec: 999,
              dayKey: '2026-11-12',
            ),
            readyWorkout(
              sportId: 'run',
              startedAt: DateTime.utc(2026, 11, 11, 5),
              durationSec: 111,
              dayKey: '2026-11-11',
            ),
          ],
        ),
      );

      expect(controller.lastDurationSec, 999);
    });
  });

  group('pace estimate', () {
    test(
      'uses the mean pace of the last five workouts with a distance',
      () async {
        final rows = <ActivityMetric>[
          for (var index = 0; index < 5; index++)
            readyWorkout(
              sportId: 'run',
              startedAt: DateTime.utc(2026, 12, 10 - index, 5),
              durationSec: 1860 + index * 372,
              distanceM: 5000 + index * 1000,
            ),
          readyWorkout(
            sportId: 'run',
            startedAt: DateTime.utc(2026, 12, 1, 5),
            durationSec: 3000,
            distanceM: 5000,
          ),
          readyWorkout(
            sportId: 'run',
            startedAt: DateTime.utc(2026, 11, 30, 5),
            durationSec: 6000,
          ),
        ];
        final controller = await _loaded(
          ReadyHarness(storedSetup: _setupFor('run'), activities: rows),
        );

        expect(controller.meanPaceSecPerKm, 372);
        expect(controller.estimatedMinutes, 31);
      },
    );

    test('uses fewer rows when fewer have a distance', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          activities: [
            for (var index = 0; index < 3; index++)
              readyWorkout(
                sportId: 'run',
                startedAt: DateTime.utc(2026, 12, 10 - index, 5),
                durationSec: 1800 + index * 180,
                distanceM: 5000,
              ),
          ],
        ),
      );

      expect(controller.meanPaceSecPerKm, 396);
      expect(controller.estimatedMinutes, 33);
    });

    test('has no estimate without a workout that carries a distance', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          activities: [
            readyWorkout(
              sportId: 'run',
              startedAt: DateTime.utc(2026, 12, 10, 5),
            ),
          ],
        ),
      );

      expect(controller.meanPaceSecPerKm, isNull);
      expect(controller.estimatedMinutes, isNull);
    });
  });

  group('planned duration', () {
    test('a time goal ends now plus its minutes', () async {
      final controller = await _loaded(
        ReadyHarness(storedSetup: _setupFor('rowing_machine')),
        sport: _sport('rowing_machine'),
      );

      expect(controller.plannedDurationSec, 1800);
      expect(controller.endsAt, DateTime.utc(2026, 12, 11, 6, 30));
    });

    test('a strength plan ends after its sets and rests', () async {
      final controller = await _loaded(
        ReadyHarness(storedSetup: _setupFor('strength')),
        sport: _sport('strength'),
      );

      expect(controller.plannedDurationSec, 600);
      expect(controller.endsAt, DateTime.utc(2026, 12, 11, 6, 10));
    });

    test('a mind and body time goal uses its own minutes', () async {
      final controller = await _loaded(
        ReadyHarness(storedSetup: _setupFor('yoga')),
        sport: _sport('yoga'),
      );

      expect(controller.plannedDurationSec, 1200);
      expect(controller.endsAt, DateTime.utc(2026, 12, 11, 6, 20));
    });

    test('every minute runs its rounds at the window', () async {
      final setup = _setupFor(
        'hiit',
        values: _setupFor('hiit').copyWith(
          hiitMode: HiitMode.everyMinute,
          hiitRounds: 10,
          hiitWorkSec: 60,
          hiitRestSec: 0,
        ),
      );
      final controller = await _loaded(
        ReadyHarness(storedSetup: setup),
        sport: _sport('hiit'),
      );

      expect(controller.plannedDurationSec, 600);
    });

    test('a game counts its periods and breaks', () async {
      final setup = _setupFor(
        'football',
        values: _setupFor(
          'football',
        ).copyWith(gameSplit: PeriodSplit.quarters, periodMin: 12, breakMin: 2),
      );
      final controller = await _loaded(
        ReadyHarness(storedSetup: setup),
        sport: _sport('football'),
      );

      expect(controller.periodCount, 4);
      expect(controller.plannedDurationSec, 3240);
    });
  });

  group('setup', () {
    test('opens on the saved setup for the sport', () async {
      final saved = _setupFor(
        'run',
        values: _setupFor(
          'run',
        ).copyWith(goal: DistanceGoal.zone, zoneLow: 3, zoneHigh: 4),
      );
      final controller = await _loaded(ReadyHarness(storedSetup: saved));

      expect(controller.setup.value.goal, DistanceGoal.zone);
      expect(controller.zoneLow, 3);
      expect(controller.zoneHigh, 4);
      expect(controller.state, ReadyPageState.heartRateZoneGoal);
    });

    test('falls back to the family defaults without a saved setup', () async {
      final controller = await _loaded(ReadyHarness());

      expect(controller.setup.value.goal, DistanceGoal.distance);
      expect(controller.distanceM, 5000);
    });

    test('a broken saved setup reads as its defaults', () async {
      final harness = ReadyHarness(storedSetup: _setupFor('run'));
      whenReadFails(harness);
      final controller = await _loaded(harness);

      expect(controller.setup.value.goal, DistanceGoal.distance);
    });

    test('goal modes follow the sport family', () async {
      final run = await _loaded(ReadyHarness(storedSetup: _setupFor('run')));
      expect(run.distanceGoals, contains(DistanceGoal.intervals));

      final walk = await _loaded(
        ReadyHarness(storedSetup: _setupFor('walk')),
        sport: _sport('walk'),
      );
      expect(walk.distanceGoals, isNot(contains(DistanceGoal.intervals)));

      final rowing = await _loaded(
        ReadyHarness(storedSetup: _setupFor('rowing_machine')),
        sport: _sport('rowing_machine'),
      );
      expect(rowing.distanceGoals, [
        DistanceGoal.none,
        DistanceGoal.time,
        DistanceGoal.zone,
      ]);

      final strength = await _loaded(
        ReadyHarness(storedSetup: _setupFor('strength')),
        sport: _sport('strength'),
      );
      expect(strength.strengthModes, const [
        StrengthMode.open,
        StrengthMode.plan,
      ]);

      final hiit = await _loaded(
        ReadyHarness(storedSetup: _setupFor('hiit')),
        sport: _sport('hiit'),
      );
      expect(hiit.hiitModes, const [
        HiitMode.free,
        HiitMode.timed,
        HiitMode.everyMinute,
      ]);

      final football = await _loaded(
        ReadyHarness(storedSetup: _setupFor('football')),
        sport: _sport('football'),
      );
      expect(football.gameSplits, const [
        PeriodSplit.halves,
        PeriodSplit.quarters,
        PeriodSplit.periods,
      ]);

      final yoga = await _loaded(
        ReadyHarness(storedSetup: _setupFor('yoga')),
        sport: _sport('yoga'),
      );
      expect(yoga.mindModes, const [MindBodyMode.open, MindBodyMode.time]);
    });

    test('start saves the setup once, not on each change', () async {
      final harness = ReadyHarness(storedSetup: _setupFor('run'));
      final controller = await _loaded(harness);

      controller.stepDistance(2);
      controller.stepTimeMinutes(1);
      expect(harness.savedSetup, isNull);

      await controller.start();

      expect(harness.savedSetup, isNotNull);
      expect(harness.savedSetup!.distanceM, 5500);
    });

    test('a failed setup save does not throw', () async {
      final harness = ReadyHarness(storedSetup: _setupFor('run'));
      final controller = await _loaded(harness);
      whenSaveFails(harness);

      await controller.start();
    });

    test(
      'distance steps by 250 metres and clamps to the OpenPencil window',
      () async {
        final controller = await _loaded(
          ReadyHarness(storedSetup: _setupFor('run')),
        );

        controller.stepDistance(1);
        expect(controller.distanceM, 5250);
        controller.stepDistance(-1);
        expect(controller.distanceM, 5000);

        controller.stepDistance(-100);
        expect(controller.distanceM, ReadyController.distanceMinM);
        controller.stepDistance(1000);
        expect(controller.distanceM, ReadyController.distanceMaxM);
      },
    );

    test('time and mind steps move in five minutes', () async {
      final rowing = await _loaded(
        ReadyHarness(storedSetup: _setupFor('rowing_machine')),
        sport: _sport('rowing_machine'),
      );
      rowing.stepTimeMinutes(1);
      expect(rowing.timeMinutes, 35);

      final yoga = await _loaded(
        ReadyHarness(storedSetup: _setupFor('yoga')),
        sport: _sport('yoga'),
      );
      yoga.stepMindMinutes(-1);
      expect(yoga.mindMinutes, 15);
      yoga.stepMindMinutes(-100);
      expect(yoga.mindMinutes, ReadyController.mindMinSec ~/ 60);
    });

    test('zone steps keep low inside high and the five zones', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor(
            'run',
            values: _setupFor(
              'run',
            ).copyWith(goal: DistanceGoal.zone, zoneLow: 2, zoneHigh: 3),
          ),
        ),
      );

      controller.stepZoneLow(5);
      expect(controller.zoneLow, 3);
      controller.stepZoneHigh(-5);
      expect(controller.zoneHigh, 3);
      controller.stepZoneHigh(9);
      expect(controller.zoneHigh, 5);
      controller.stepZoneLow(-9);
      expect(controller.zoneLow, 1);
    });

    test('zone ranges come from the shared five zone model', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor(
            'run',
            values: _setupFor('run').copyWith(goal: DistanceGoal.zone),
          ),
        ),
      );

      expect(controller.zoneRange(1), (low: 96, high: 114));
      expect(controller.zoneRange(2), (low: 115, high: 133));
      expect(controller.zoneRange(3), (low: 134, high: 152));
      expect(controller.zoneRange(5), (low: 172, high: 172));
    });

    test('a profile without an age falls back to 190', () async {
      final controller = await _loaded(
        ReadyHarness(profile: const UserProfileDetails()),
      );

      expect(controller.zoneRange(1), (low: 95, high: 113));
    });

    test('a failed profile read falls back to 190', () async {
      final controller = await _loaded(ReadyHarness(profileFail: true));

      expect(controller.zoneRange(1), (low: 95, high: 113));
    });

    test('the zone ranges are unresolved before the maximum is read', () {
      final harness = ReadyHarness();
      final controller = harness.controller();

      expect(controller.zoneRange(1), isNull);
    });

    test('interval steppers use OpenPencil step sizes', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor(
            'run',
            values: _setupFor('run').copyWith(goal: DistanceGoal.intervals),
          ),
        ),
      );

      controller.stepIntervalReps(1);
      expect(controller.intervalReps, 7);
      controller.stepIntervalRepDistance(1);
      expect(controller.intervalRepDistanceM, 500);
      controller.stepIntervalRepDistance(-100);
      expect(
        controller.intervalRepDistanceM,
        ReadyController.intervalDistanceMinM,
      );
      controller.stepIntervalRest(-1);
      expect(controller.intervalRestSec, 75);
      controller.stepIntervalRest(-100);
      expect(controller.intervalRestSec, 0);
    });

    test('strength, HIIT and game steppers move by their steps', () async {
      final strength = await _loaded(
        ReadyHarness(storedSetup: _setupFor('strength')),
        sport: _sport('strength'),
      );
      strength.stepStrengthSets(1);
      expect(strength.strengthSets, 5);
      strength.stepStrengthRest(-1);
      expect(strength.strengthRestSec, 75);

      final hiit = await _loaded(
        ReadyHarness(storedSetup: _setupFor('hiit')),
        sport: _sport('hiit'),
      );
      hiit.stepHiitRounds(1);
      expect(hiit.hiitRounds, 9);
      hiit.stepHiitWork(1);
      expect(hiit.hiitWorkSec, 25);
      hiit.stepHiitRest(-1);
      expect(hiit.hiitRestSec, 5);

      final football = await _loaded(
        ReadyHarness(storedSetup: _setupFor('football')),
        sport: _sport('football'),
      );
      football.stepGamePeriod(-1);
      expect(football.gamePeriodMin, 40);
      football.stepGameBreak(1);
      expect(football.gameBreakMin, 20);
    });

    test('HIIT presets set their work and rest', () async {
      final controller = await _loaded(
        ReadyHarness(storedSetup: _setupFor('hiit')),
        sport: _sport('hiit'),
      );

      controller.setHiitPreset(HiitPreset.fortyTwenty);
      expect(controller.setup.value.hiitPreset, HiitPreset.fortyTwenty);
      expect(controller.hiitWorkSec, 40);
      expect(controller.hiitRestSec, 20);

      controller.setHiitPreset(HiitPreset.tabata);
      expect(controller.hiitWorkSec, 20);
      expect(controller.hiitRestSec, 10);
    });

    test('the every minute window steps by fifteen seconds', () async {
      final setup = _setupFor(
        'hiit',
        values: _setupFor('hiit').copyWith(
          hiitMode: HiitMode.everyMinute,
          hiitWorkSec: 60,
          hiitRestSec: 0,
        ),
      );
      final controller = await _loaded(
        ReadyHarness(storedSetup: setup),
        sport: _sport('hiit'),
      );

      expect(controller.hiitRoundEverySec, 60);
      controller.stepRoundEvery(1);
      expect(controller.hiitRoundEverySec, 75);
      controller.stepRoundEvery(-100);
      expect(controller.hiitRoundEverySec, ReadyController.everyMinuteMinSec);
    });

    test('toggles flip every setup switch', () async {
      final controller = await _loaded(
        ReadyHarness(storedSetup: _setupFor('run')),
      );

      final setup = controller.setup.value;
      controller.toggleTrackSets();
      controller.toggleLogReps();
      controller.toggleEndRestEarly();
      controller.toggleWarmUp();
      controller.toggleQuietStrap();
      controller.toggleAskToEnd();
      controller.toggleTrackSets();
      controller.toggleLogReps();
      controller.toggleEndRestEarly();
      controller.toggleWarmUp();
      controller.toggleQuietStrap();
      controller.toggleAskToEnd();

      expect(controller.setup.value.trackSets, setup.trackSets);
      expect(controller.setup.value.logReps, setup.logReps);
      expect(controller.setup.value.endRestEarly, setup.endRestEarly);
      expect(controller.setup.value.warmUp, setup.warmUp);
      expect(controller.setup.value.quietStrap, setup.quietStrap);
      expect(controller.setup.value.askToEnd, setup.askToEnd);
    });
  });

  group('location', () {
    test('turn on asks for the permission and clears the strip', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          locationAllowed: false,
          locationAfterRequest: true,
        ),
      );
      expect(controller.state, ReadyPageState.locationOff);

      await controller.requestLocation();

      expect(controller.locationGranted.value, isTrue);
      expect(controller.state, ReadyPageState.distanceGoal);
    });

    test('Outdoor off clears the strip and on checks again', () async {
      final controller = await _loaded(
        ReadyHarness(storedSetup: _setupFor('run'), locationAllowed: false),
      );
      expect(controller.state, ReadyPageState.locationOff);

      await controller.toggleOutdoor();
      expect(controller.state, ReadyPageState.indoorOutdoorOff);

      await controller.toggleOutdoor();
      expect(controller.state, ReadyPageState.locationOff);
    });
  });

  group('saved plans', () {
    test('saves the interval setup under the typed name', () async {
      final harness = ReadyHarness(
        storedSetup: _setupFor(
          'run',
          values: _setupFor('run').copyWith(goal: DistanceGoal.intervals),
        ),
      );
      final controller = await _loaded(harness);

      controller.openSavePlan(name: 'Track 400s');
      await controller.savePlan();

      final sent = harness.sentPlan!;
      expect(sent.id, isEmpty);
      expect(sent.name, 'Track 400s');
      expect(sent.reps, 6);
      expect(sent.repDistanceM, 400);
      expect(sent.repSec, isNull);
      expect(sent.restSec, 90);
      expect(sent.sportId, 'run');
      expect(controller.state, ReadyPageState.intervalsSaved);
      expect(controller.savedPlanCount, 1);
      expect(controller.sheetOpen, isFalse);
    });

    test('saves a time plan when the setup has no rep distance', () async {
      final harness = ReadyHarness(
        storedSetup: _setupFor(
          'run',
          values: _setupFor('run').copyWith(
            goal: DistanceGoal.intervals,
            intervalRepDistanceM: null,
            intervalRepSec: 90,
          ),
        ),
      );
      final controller = await _loaded(harness);

      controller.openSavePlan(name: 'Tempo reps');
      await controller.savePlan();

      expect(harness.sentPlan!.repDistanceM, isNull);
      expect(harness.sentPlan!.repSec, 90);
    });

    test('a failed save keeps the name and reopens for retry', () async {
      final harness = ReadyHarness(
        storedSetup: _setupFor(
          'run',
          values: _setupFor('run').copyWith(goal: DistanceGoal.intervals),
        ),
      );
      final controller = await _loaded(harness);
      whenSavePlanFails(harness);

      controller.openSavePlan(name: 'Hill reps');
      await controller.savePlan();

      expect(controller.state, ReadyPageState.saveFailed);
      expect(controller.planName.value, 'Hill reps');
      expect(controller.sheetOpen, isTrue);

      whenSavePlanSucceeds(harness);
      await controller.retrySave();

      expect(controller.state, ReadyPageState.intervalsSaved);
      expect(harness.sentPlan!.name, 'Hill reps');
    });

    test('an empty name does not call the server', () async {
      final harness = ReadyHarness(
        storedSetup: _setupFor(
          'run',
          values: _setupFor('run').copyWith(goal: DistanceGoal.intervals),
        ),
      );
      final controller = await _loaded(harness);

      controller.openSavePlan();
      await controller.savePlan();

      expect(harness.sentPlan, isNull);
      expect(controller.state, ReadyPageState.saveIntervalsSheet);
    });

    test(
      'the count stops at ten and the toast counts the saved plan',
      () async {
        final plans = [
          for (var index = 0; index < 9; index++)
            readyPlan(id: 'pln_$index', name: 'Plan $index'),
        ];
        final controller = await _loaded(
          ReadyHarness(
            storedSetup: _setupFor(
              'run',
              values: _setupFor('run').copyWith(goal: DistanceGoal.intervals),
            ),
            plans: plans,
          ),
        );

        expect(controller.canSavePlan, isTrue);
        expect(controller.savedPlanCount, 9);

        controller.openSavePlan(name: 'Track 400s');
        await controller.savePlan();

        expect(controller.savedPlanCount, 10);
        expect(controller.canSavePlan, isFalse);
        expect(controller.state, ReadyPageState.intervalsSaved);
      },
    );

    test('a tenth plan already saved stops the server call', () async {
      final plans = [
        for (var index = 0; index < 10; index++)
          readyPlan(id: 'pln_$index', name: 'Plan $index'),
      ];
      final harness = ReadyHarness(
        storedSetup: _setupFor(
          'run',
          values: _setupFor('run').copyWith(goal: DistanceGoal.intervals),
        ),
        plans: plans,
      );
      final controller = await _loaded(harness);

      expect(controller.canSavePlan, isFalse);
      controller.openSavePlan(name: 'Track 400s');
      expect(controller.state, ReadyPageState.planLimit);
      await controller.savePlan();

      expect(harness.sentPlan, isNull);
      expect(controller.planLimitReached, isTrue);
      expect(controller.sheetOpen, isTrue);
      expect(controller.state, ReadyPageState.planLimit);
    });

    test('a server workout_plan_limit refusal shows the limit state', () async {
      final plans = [
        for (var index = 0; index < ReadyController.planLimit - 1; index++)
          readyPlan(id: 'pln_$index', name: 'Plan $index'),
      ];
      final harness = ReadyHarness(
        storedSetup: _setupFor(
          'run',
          values: _setupFor('run').copyWith(goal: DistanceGoal.intervals),
        ),
        plans: plans,
      );
      final controller = await _loaded(harness);
      when(() => harness.readPlans.save(any())).thenThrow(
        const ApiException(
          type: ApiFailureType.clientError,
          path: '/api/workout-plans',
          statusCode: 422,
          code: 'workout_plan_limit',
        ),
      );

      expect(controller.canSavePlan, isTrue);
      controller.openSavePlan(name: 'Track 400s');
      await controller.savePlan();

      expect(controller.savedPlanCount, 9);
      expect(controller.planLimitReached, isTrue);
      expect(controller.sheetOpen, isTrue);
      expect(controller.state, ReadyPageState.planLimit);
      expect(controller.planName.value, 'Track 400s');
    });

    test('a plan the server no longer has is not selected', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor(
            'run',
            values: _setupFor('run').copyWith(goal: DistanceGoal.intervals),
          ),
          plans: [
            readyPlan(
              id: 'pln_hill',
              name: 'Hill reps',
              reps: 8,
              repDistanceM: 800,
              restSec: 120,
            ),
          ],
        ),
      );

      expect(controller.selectedPlanId, isNull);
      expect(controller.plansForSport.map((plan) => plan.name), ['Hill reps']);
    });

    test(
      'only the sport plans are offered and a matching one is selected',
      () async {
        final controller = await _loaded(
          ReadyHarness(
            storedSetup: _setupFor(
              'run',
              values: _setupFor('run').copyWith(goal: DistanceGoal.intervals),
            ),
            plans: [
              readyPlan(id: 'pln_tue', name: 'Tue intervals'),
              readyPlan(
                id: 'pln_hill',
                name: 'Hill reps',
                reps: 8,
                restSec: 120,
              ),
              readyPlan(
                id: 'pln_yoga',
                name: 'Yoga flow',
                sportId: 'yoga',
                repDistanceM: null,
                repSec: 60,
              ),
            ],
          ),
        );

        expect(controller.plansForSport.map((plan) => plan.id), [
          'pln_tue',
          'pln_hill',
        ]);
        expect(controller.selectedPlanId, 'pln_tue');
        expect(controller.applyPlan(controller.plansForSport[1]), isTrue);
        expect(controller.intervalReps, 8);
        expect(controller.intervalRestSec, 120);
        expect(controller.selectedPlanId, 'pln_hill');
      },
    );

    test('a time plan replaces the distance setup', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor(
            'run',
            values: _setupFor('run').copyWith(goal: DistanceGoal.intervals),
          ),
          plans: [readyPlan(repDistanceM: null, repSec: 90)],
        ),
      );
      final plan = readyPlan(repDistanceM: null, repSec: 90);

      expect(controller.applyPlan(plan), isTrue);
      expect(controller.intervalRepDistanceM, isNull);
      expect(controller.intervalRepSec, 90);
      expect(controller.selectedPlanId, 'pln_tue');
      expect(controller.plannedDurationSec, 18 * 60);
    });

    test('Retry reloads the plans card', () async {
      final harness = ReadyHarness(
        storedSetup: _setupFor('run'),
        plansFail: true,
      );
      final controller = await _loaded(harness);
      expect(controller.plansStatus.value, LoadStatus.failed);

      whenPlanFetchSucceeds(harness, [readyPlan()]);
      await controller.retryPlans();

      expect(controller.plansStatus.value, LoadStatus.ready);
      expect(controller.savedPlanCount, 1);
    });
  });

  group('strap battery', () {
    test('20 percent and not charging shows the low battery strip', () async {
      final controller = await _loaded(
        ReadyHarness(storedSetup: _setupFor('run'), battery: 20),
      );

      expect(controller.batteryLow, isTrue);
      expect(controller.state, ReadyPageState.strapBatteryLow);
    });

    test('21 percent stays on the frame', () async {
      final controller = await _loaded(
        ReadyHarness(storedSetup: _setupFor('run'), battery: 21),
      );

      expect(controller.batteryLow, isFalse);
      expect(controller.state, ReadyPageState.distanceGoal);
    });

    test('charging hides the strip at 20 percent', () async {
      final charging = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          battery: 20,
          batteryStatus: readyBatteryStatus(
            level: 20,
            chargeState: StrapChargeState.charging,
          ),
        ),
      );

      expect(charging.batteryCharging.value, isTrue);
      expect(charging.batteryLow, isFalse);
      expect(charging.state, ReadyPageState.distanceGoal);

      final full = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          battery: 20,
          batteryStatus: readyBatteryStatus(
            level: 20,
            chargeState: StrapChargeState.full,
          ),
        ),
      );

      expect(full.batteryCharging.value, isTrue);
      expect(full.state, ReadyPageState.distanceGoal);
    });

    test('the strap status supplies the level when it is newer', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          battery: 84,
          batteryStatus: readyBatteryStatus(level: 18),
        ),
      );

      expect(controller.batteryPercent.value, 18);
      expect(controller.state, ReadyPageState.strapBatteryLow);
    });

    test('the other strips outrank low battery', () async {
      final connectivity = ConnectivityState()
        ..markSavedCopy(DateTime.utc(2026, 12, 11, 5));
      final offline = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          battery: 18,
          connectivity: connectivity,
        ),
      );
      expect(offline.state, ReadyPageState.offline);

      final noLocation = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          battery: 18,
          locationAllowed: false,
        ),
      );
      expect(noLocation.state, ReadyPageState.locationOff);

      final noStrap = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          battery: 18,
          live: const LiveHrState(),
        ),
      );
      expect(noStrap.state, ReadyPageState.strapNotConnected);

      final error = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          battery: 18,
          plansFail: true,
          activitiesFail: true,
        ),
      );
      expect(error.state, ReadyPageState.error);
    });

    test('the strip keeps the frame content, note and Start', () async {
      final harness = ReadyHarness(
        storedSetup: _setupFor('run'),
        battery: 18,
        notes: {'workouts.ready.00-distance-goal': 'monday took 42:18'},
      );
      final controller = await _loaded(harness);

      expect(controller.state, ReadyPageState.strapBatteryLow);
      expect(controller.frameState, ReadyPageState.distanceGoal);
      expect(controller.lastTimeFigures, const [
        LastTimeFigure.time,
        LastTimeFigure.distance,
        LastTimeFigure.averageBpm,
      ]);
      expect(controller.noteSlot, 'workouts.ready.00-distance-goal');
      expect(controller.note, 'monday took 42:18');

      await controller.start();
      expect(harness.savedSetup, isNotNull);
    });
  });

  group('notes and the strap header', () {
    test('a notes failure leaves the page loaded without a note', () async {
      final controller = await _loaded(
        ReadyHarness(storedSetup: _setupFor('run'), notesFail: true),
      );

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.note, isNull);
    });

    test('the note follows the state row', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('run'),
          notes: {
            'workouts.ready.00-distance-goal': 'monday took 42:18',
            'workouts.ready.01-time-goal': '28:10 last time',
            'workouts.ready.06-game-periods': 'phone can stay in your bag',
            'workouts.ready.07-indoor-outdoor-off': 'treadmill today',
            'workouts.ready.08-last-time-figures': 'beat monday?',
            'workouts.ready.18-mind-and-body': 'breathe slow',
          },
        ),
      );

      expect(controller.note, 'monday took 42:18');
      controller.setDistanceGoal(DistanceGoal.none);
      expect(controller.note, 'beat monday?');
      controller.setDistanceGoal(DistanceGoal.time);
      expect(controller.note, '28:10 last time');
      controller.setDistanceGoal(DistanceGoal.distance);
      controller.setup.value = controller.setup.value.copyWith(outdoor: false);
      expect(controller.note, 'treadmill today');
      controller.setup.value = controller.setup.value.copyWith(outdoor: true);
    });

    test(
      'the header shows bpm only while fresh and keeps the battery',
      () async {
        final fresh = await _loaded(
          ReadyHarness(
            storedSetup: _setupFor('run'),
            live: const LiveHrState(phase: LiveHrPhase.fresh, bpm: 64),
            battery: 84,
          ),
        );
        expect(fresh.bpm, 64);
        expect(fresh.batteryPercent.value, 84);
        expect(fresh.strapConnected, isTrue);

        final stale = await _loaded(
          ReadyHarness(
            storedSetup: _setupFor('run'),
            live: const LiveHrState(phase: LiveHrPhase.stale, bpm: 64),
          ),
        );
        expect(stale.bpm, isNull);
        expect(stale.strapConnected, isTrue);
      },
    );

    test('HIIT rounds come from the last workout detail', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('hiit'),
          activities: [
            readyWorkout(
              sportId: 'hiit',
              startedAt: DateTime.utc(2026, 12, 1, 5),
              id: 'act_hiit',
            ),
          ],
          detailRounds: 8,
        ),
        sport: _sport('hiit'),
      );

      expect(controller.lastRounds, 8);
    });

    test('a failed detail leaves the HIIT rounds empty', () async {
      final controller = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor('hiit'),
          activities: [
            readyWorkout(
              sportId: 'hiit',
              startedAt: DateTime.utc(2026, 12, 1, 5),
              id: 'act_hiit',
            ),
          ],
          detailFail: true,
        ),
        sport: _sport('hiit'),
      );

      expect(controller.lastRounds, isNull);
      expect(controller.lastTimeStatus.value, LoadStatus.ready);
    });

    test('LAST TIME figures follow the frame', () async {
      final run = await _loaded(ReadyHarness(storedSetup: _setupFor('run')));
      expect(run.lastTimeFigures, const [
        LastTimeFigure.time,
        LastTimeFigure.distance,
        LastTimeFigure.averageBpm,
      ]);

      final rowing = await _loaded(
        ReadyHarness(storedSetup: _setupFor('rowing_machine')),
        sport: _sport('rowing_machine'),
      );
      expect(rowing.lastTimeFigures, const [
        LastTimeFigure.time,
        LastTimeFigure.averageBpm,
        LastTimeFigure.calories,
      ]);

      final strength = await _loaded(
        ReadyHarness(storedSetup: _setupFor('strength')),
        sport: _sport('strength'),
      );
      expect(strength.lastTimeFigures, const [
        LastTimeFigure.sets,
        LastTimeFigure.time,
        LastTimeFigure.averageBpm,
      ]);

      final hiit = await _loaded(
        ReadyHarness(storedSetup: _setupFor('hiit')),
        sport: _sport('hiit'),
      );
      expect(hiit.lastTimeFigures, const [
        LastTimeFigure.rounds,
        LastTimeFigure.peakBpm,
        LastTimeFigure.calories,
      ]);
      expect(hiit.lastRounds, isNull);

      final yoga = await _loaded(
        ReadyHarness(storedSetup: _setupFor('yoga')),
        sport: _sport('yoga'),
      );
      expect(yoga.lastTimeFigures, const [
        LastTimeFigure.time,
        LastTimeFigure.averageBpm,
        LastTimeFigure.lowBpm,
      ]);

      final intervals = await _loaded(
        ReadyHarness(
          storedSetup: _setupFor(
            'run',
            values: _setupFor('run').copyWith(goal: DistanceGoal.intervals),
          ),
        ),
      );
      expect(intervals.lastTimeFigures, isEmpty);
    });
  });
}

void whenCallFails(ReadyHarness harness) {
  when(
    () => harness.readPlans.save(any()),
  ).thenThrow(const ApiException(type: ApiFailureType.serverError, path: ''));
}

void whenReadFails(ReadyHarness harness) {
  when(
    () => harness.storage.read(any()),
  ).thenThrow(const ApiException(type: ApiFailureType.serverError, path: ''));
}

void whenSaveFails(ReadyHarness harness) {
  when(
    () => harness.storage.save(any(), any()),
  ).thenThrow(const ApiException(type: ApiFailureType.serverError, path: ''));
}

void whenSavePlanFails(ReadyHarness harness) {
  when(
    () => harness.readPlans.save(any()),
  ).thenThrow(const ApiException(type: ApiFailureType.serverError, path: ''));
}

void whenSavePlanSucceeds(ReadyHarness harness) {
  when(() => harness.readPlans.save(any())).thenAnswer((invocation) async {
    final plan = invocation.positionalArguments.first as IntervalPlan;
    harness.sentPlan = plan;
    return IntervalPlan(
      id: 'pln_retry',
      name: plan.name,
      reps: plan.reps,
      repDistanceM: plan.repDistanceM,
      repSec: plan.repSec,
      restSec: plan.restSec,
      sportId: plan.sportId,
    );
  });
}

void whenPlanFetchSucceeds(ReadyHarness harness, List<IntervalPlan> plans) {
  when(() => harness.readPlans.fetch()).thenAnswer((_) async => plans);
}
