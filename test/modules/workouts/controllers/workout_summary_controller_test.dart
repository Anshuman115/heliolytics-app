import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/activity_detail.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/modules/workouts/controllers/workout_summary_controller.dart';

import '../support/workout_summary_fixture.dart';

Future<WorkoutSummaryController> _loaded(WorkoutSummaryHarness harness) async {
  final controller = harness.controller();
  await controller.load();
  return controller;
}

/// The page as GetX opens it, listening for the upload.
Future<WorkoutSummaryController> _opened(WorkoutSummaryHarness harness) async {
  final controller = harness.controller()..onInit();
  addTearDown(controller.onClose);
  await pumpEventQueue();
  return controller;
}

void main() {
  group('page state', () {
    test('every OpenPencil state is reachable from its data', () async {
      final seen = <WorkoutSummaryState>{};

      seen.add(WorkoutSummaryHarness().controller().state);

      seen.add((await _loaded(WorkoutSummaryHarness())).state);
      seen.add(
        (await _loaded(
          WorkoutSummaryHarness(
            detail: workoutSummaryDetail(sets: strengthSets()),
          ),
        )).state,
      );
      seen.add(
        (await _loaded(
          WorkoutSummaryHarness(
            detail: workoutSummaryDetail(rounds: hiitRounds()),
          ),
        )).state,
      );
      seen.add(
        (await _loaded(
          WorkoutSummaryHarness(
            detail: workoutSummaryDetail(
              sportType: 60,
              sportName: 'Yoga',
              durationSec: 900,
              avgHr: 68,
              maxHr: 78,
              zones: const [],
            ),
            samples: mindSamples(),
          ),
        )).state,
      );
      seen.add(
        (await _loaded(
          WorkoutSummaryHarness(
            detail: workoutSummaryDetail(
              avgHr: null,
              maxHr: null,
              minHr: null,
              hrDropBpm: null,
              zones: const [],
            ),
          ),
        )).state,
      );
      seen.add((await _loaded(WorkoutSummaryHarness(detailFail: true))).state);

      final offlineHarness = WorkoutSummaryHarness();
      final offline = await _loaded(offlineHarness);
      offlineHarness.connectivity.offline.value = true;
      seen.add(offline.state);

      final info = await _loaded(WorkoutSummaryHarness());
      info.openLoadInfo();
      seen.add(info.state);
      info.closeLoadInfo();
      info.openTimeToRecover();
      seen.add(info.state);

      final local = await _loaded(WorkoutSummaryHarness.local());
      seen.add(local.state);

      final saving = await _loaded(WorkoutSummaryHarness.local(notSaved: false));
      seen.add(saving.state);

      expect(seen, WorkoutSummaryState.values.toSet());
    });

    test('loading while the first read runs', () {
      final controller = WorkoutSummaryHarness().controller();
      expect(controller.state, WorkoutSummaryState.loading);
      expect(controller.status.value, LoadStatus.loading);
    });

    test('failed when the read throws and nothing loaded', () async {
      final controller = await _loaded(WorkoutSummaryHarness(detailFail: true));
      expect(controller.state, WorkoutSummaryState.failed);
      expect(controller.status.value, LoadStatus.failed);
      expect(controller.detail.value, isNull);
    });

    test(
      'offline without a previous load is failed, with one keeps the detail',
      () async {
        final offlineNoLoad = WorkoutSummaryHarness(
          detailFail: true,
          connectivity: ConnectivityState()..offline.value = true,
        );
        final noLoad = await _loaded(offlineNoLoad);
        expect(noLoad.state, WorkoutSummaryState.failed);

        final harness = WorkoutSummaryHarness();
        final controller = await _loaded(harness);
        expect(controller.state, WorkoutSummaryState.run);
        harness.connectivity.offline.value = true;
        expect(controller.state, WorkoutSummaryState.offline);
        harness.connectivity.offline.value = false;
        expect(controller.state, WorkoutSummaryState.run);
      },
    );

    test('a failed reread keeps the last good detail', () async {
      final harness = WorkoutSummaryHarness();
      final controller = await _loaded(harness);
      final good = controller.detail.value;
      harness.detailFail = true;
      await controller.load();
      expect(controller.detail.value, same(good));
      expect(controller.state, WorkoutSummaryState.failed);
    });

    test('no HR readings when avg, max and zones are all absent', () async {
      final controller = await _loaded(
        WorkoutSummaryHarness(
          detail: workoutSummaryDetail(
            avgHr: null,
            maxHr: null,
            zones: const [],
          ),
        ),
      );
      expect(controller.state, WorkoutSummaryState.noHrReadings);
    });

    test('strength wins over rounds and mind', () async {
      final controller = await _loaded(
        WorkoutSummaryHarness(
          detail: workoutSummaryDetail(
            sportType: 60,
            sets: strengthSets(),
            rounds: hiitRounds(),
          ),
        ),
      );
      expect(controller.state, WorkoutSummaryState.strength);
    });

    test('rounds win over mind', () async {
      final controller = await _loaded(
        WorkoutSummaryHarness(
          detail: workoutSummaryDetail(sportType: 60, rounds: hiitRounds()),
        ),
      );
      expect(controller.state, WorkoutSummaryState.hiitRounds);
    });

    test('load info and time to recover open and close', () async {
      final controller = await _loaded(WorkoutSummaryHarness());
      controller.openLoadInfo();
      expect(controller.state, WorkoutSummaryState.loadInfo);
      controller.closeLoadInfo();
      expect(controller.state, WorkoutSummaryState.run);
      controller.openTimeToRecover();
      expect(controller.state, WorkoutSummaryState.timeToRecover);
      controller.closeTimeToRecover();
      expect(controller.state, WorkoutSummaryState.run);
    });
  });

  group('getters', () {
    test(
      'sport 223 and an unknown id use the shared sport naming rule',
      () async {
        final strap = await _loaded(
          WorkoutSummaryHarness(
            detail: workoutSummaryDetail(sportType: 223, sportName: ''),
          ),
        );
        final unknown = await _loaded(
          WorkoutSummaryHarness(
            detail: workoutSummaryDetail(sportType: 9999, sportName: ''),
          ),
        );

        expect(strap.sportName, 'Activity');
        expect(unknown.sportName, 'Activity 9999');
      },
    );

    test('served values pass through with their labels', () async {
      final harness = WorkoutSummaryHarness();
      final controller = await _loaded(harness);

      expect(controller.sportName, 'Outdoor Running');
      expect(controller.sportType, 1);
      expect(controller.distanceM, 6000);
      expect(controller.durationSec, 2538);
      expect(controller.splits, hasLength(2));
      expect(controller.trainingLoad, 8.6);
      expect(controller.loadUsual, 7.4);
      expect(controller.trainingEffect, 3.4);
      expect(controller.trainingEffectLabel, 'Builds');
      expect(controller.recoveryHours, 22);
      expect(controller.hrDropBpm, 24);
      expect(controller.hrDropLabel, 'faster than usual');
      expect(controller.vo2Max, 46);
      expect(controller.zones, hasLength(2));
      expect(controller.compareToLast?.paceDeltaSec, -8);
      expect(controller.compareLabel, '8 s/km faster');
      expect(controller.steps, 6120);
      expect(controller.calories, 412);
      expect(controller.avgHr, 148);
      expect(controller.maxHr, 176);
      expect(controller.elevationGainM, 42);
      expect(controller.recoveryHoursLeft, 18);
      expect(controller.recoveryReadyAt, DateTime.utc(2026, 12, 7, 0, 22));
      verify(() => harness.readNotes.fetchDay(workoutSummaryDayKey)).called(1);
      verify(
        () => harness.readRecovery.fetchDay(workoutSummaryDayKey),
      ).called(1);
    });

    test('the served recovery window wins over the detail hours', () async {
      final controller = await _loaded(
        WorkoutSummaryHarness(
          detail: workoutSummaryDetail(recoveryHours: 12),
          servedWindow: 22,
        ),
      );
      expect(controller.recoveryHours, 22);
    });

    test('absent labels stay null', () async {
      final controller = await _loaded(
        WorkoutSummaryHarness(
          detail: workoutSummaryDetail(
            trainingEffectLabel: null,
            hrDropLabel: null,
            compareToLast: const ActivityCompare(
              id: 'act_00Z',
              distanceM: 5000,
              paceDeltaSec: -8,
            ),
          ),
        ),
      );
      expect(controller.trainingEffectLabel, isNull);
      expect(controller.hrDropLabel, isNull);
      expect(controller.compareLabel, isNull);
    });

    test('a recovery read failure leaves the recovery values null', () async {
      final controller = await _loaded(
        WorkoutSummaryHarness(recoveryFail: true),
      );
      expect(controller.state, WorkoutSummaryState.run);
      expect(controller.recoveryHoursLeft, isNull);
      expect(controller.recoveryFailed, isTrue);
    });
  });

  group('strength rules', () {
    test('liftedKg sums done sets only and counts are exact', () async {
      final controller = await _loaded(
        WorkoutSummaryHarness(
          detail: workoutSummaryDetail(sets: strengthSets()),
        ),
      );
      // Squat 8x60 twice plus Bench 8x45; the skipped Row set is out.
      expect(controller.liftedKg, 1320);
      expect(controller.setsDone, 3);
      expect(controller.setsTotal, 4);
    });

    test('sets group by exercise in order', () async {
      final controller = await _loaded(
        WorkoutSummaryHarness(
          detail: workoutSummaryDetail(sets: strengthSets()),
        ),
      );
      final groups = controller.exerciseSets;
      expect(groups.map((group) => group.exercise), [
        'Squat',
        'Bench press',
        'Row',
      ]);
      expect(groups.first.sets, hasLength(2));
      expect(groups.last.sets.single.done, isFalse);
    });
  });

  group('HIIT rules', () {
    test('hardest round is the highest peak', () async {
      final controller = await _loaded(
        WorkoutSummaryHarness(
          detail: workoutSummaryDetail(rounds: hiitRounds()),
        ),
      );
      expect(controller.hardestRound?.round, 6);
      expect(controller.hardestRound?.bpm, 181);
      expect(controller.rounds, hasLength(8));
    });

    test('a tie picks the lower round number', () async {
      final controller = await _loaded(
        WorkoutSummaryHarness(
          detail: workoutSummaryDetail(
            rounds: const [
              ActivityRound(round: 5, bpm: 181),
              ActivityRound(round: 3, bpm: 181),
              ActivityRound(round: 7, bpm: 170),
            ],
          ),
        ),
      );
      expect(controller.hardestRound?.round, 3);
    });
  });

  group('mind rules', () {
    test('start, end and lowest come from the series window', () async {
      final harness = WorkoutSummaryHarness(
        detail: workoutSummaryDetail(
          sportType: 60,
          sportName: 'Yoga',
          durationSec: 900,
          avgHr: 68,
          maxHr: 78,
          zones: const [],
        ),
        samples: mindSamples(),
      );
      final controller = await _loaded(harness);
      expect(controller.state, WorkoutSummaryState.mind);
      expect(controller.hrStart, 78);
      expect(controller.hrEnd, 62);
      expect(controller.hrMin, 59);
      verify(
        () => harness.readSeries.fetchHeartRateForDay(workoutSummaryDayKey),
      ).called(1);
    });

    test('a failed series read keeps only the lowest served with the workout', () async {
      final harness = WorkoutSummaryHarness(
        detail: workoutSummaryDetail(
          sportType: 60,
          sportName: 'Yoga',
          durationSec: 900,
          avgHr: 68,
          maxHr: 78,
          zones: const [],
        ),
        seriesFail: true,
      );
      final controller = await _loaded(harness);
      expect(controller.state, WorkoutSummaryState.mind);
      expect(controller.hrStart, isNull);
      expect(controller.hrEnd, isNull);
      expect(controller.hrMin, 98);
      expect(controller.mindSeriesFailed, isTrue);
    });

    test('every served workout keeps the heart rate of its window', () async {
      final controller = await _loaded(
        WorkoutSummaryHarness(samples: mindSamples()),
      );
      expect([for (final sample in controller.samples) sample.bpm], [78, 59, 62, 95]);
    });
  });

  group('notes', () {
    test('the note comes from the served slot for the current state', () async {
      final controller = await _loaded(
        WorkoutSummaryHarness(
          detail: workoutSummaryDetail(sets: strengthSets()),
          notes: const {
            'workouts.summary.strength': 'eight sets done',
            'workouts.summary.run': 'negative split',
          },
        ),
      );
      expect(controller.state, WorkoutSummaryState.strength);
      expect(controller.noteSlot, 'workouts.summary.strength');
      expect(controller.note, 'eight sets done');
    });

    test('no slot means no note', () async {
      final controller = await _loaded(WorkoutSummaryHarness());
      expect(controller.noteSlot, 'workouts.summary.run');
      expect(controller.note, isNull);
    });

    test(
      'a failed note read leaves the notes null and the screen ready',
      () async {
        final controller = await _loaded(
          WorkoutSummaryHarness(notesFail: true),
        );
        expect(controller.state, WorkoutSummaryState.run);
        expect(controller.note, isNull);
      },
    );
  });

  group('async order', () {
    test('a stale reply is ignored', () async {
      final harness = WorkoutSummaryHarness();
      final gate = Completer<ActivityDetail>();
      harness.detailGate = gate;
      final controller = harness.controller();
      final first = controller.load();

      harness.detailGate = null;
      harness.detail = workoutSummaryDetail(sportType: 52, sportName: 'Newer');
      final second = controller.load();
      await second;
      expect(controller.sportName, 'Newer');

      gate.complete(workoutSummaryDetail(sportType: 1, sportName: 'Stale'));
      await first;
      expect(controller.sportName, 'Newer');
      expect(controller.state, WorkoutSummaryState.run);
    });

    test('Retry repeats the same reads', () async {
      final harness = WorkoutSummaryHarness();
      final controller = harness.controller();
      await controller.load();
      clearInteractions(harness.readActivities);
      clearInteractions(harness.readNotes);
      clearInteractions(harness.readRecovery);
      await controller.load();
      verify(
        () => harness.readActivities.fetchDetail(workoutSummaryId),
      ).called(1);
      verify(() => harness.readNotes.fetchDay(workoutSummaryDayKey)).called(1);
      verify(
        () => harness.readRecovery.fetchDay(workoutSummaryDayKey),
      ).called(1);
    });
  });

  group('phone copy', () {
    test('a mind workout draws its own readings until the strap syncs', () async {
      final start = DateTime.utc(2026, 12, 11, 1, 40);
      final harness = WorkoutSummaryHarness.local(
        notSaved: false,
        servedId: 'act_saved',
        detail: workoutSummaryDetail(
          id: 'act_saved',
          sportType: 60,
          sportName: 'Yoga',
        ),
        recording: workoutSummaryLocalRecording().copyWith(
          session: WorkoutSession(
            sportId: 'yoga',
            sportFamily: WorkoutSportFamily.mindBody,
            state: WorkoutSessionState.finished,
            startedAt: start,
            endedAt: start.add(const Duration(minutes: 5)),
            hrSamples: [
              for (final (index, hr) in [62, 55, 57].indexed)
                WorkoutHrSample(at: start.add(Duration(minutes: index)), hr: hr),
            ],
          ),
        ),
      );
      final controller = await _opened(harness);
      (int?, int?, int?) shown() =>
          (controller.hrStart, controller.hrEnd, controller.hrMin);
      expect(shown(), (62, 57, 55));

      await harness.recorder!.push();
      await pumpEventQueue();

      expect(controller.state, WorkoutSummaryState.mind);
      expect(shown(), (62, 57, 55));
    });

    test('loads the not-saved state from the recorder', () async {
      final harness = WorkoutSummaryHarness.local(
        notes: const {'workouts.summary.notSaved': 'negative split'},
      );
      final controller = await _loaded(harness);

      expect(controller.state, WorkoutSummaryState.notSaved);
      expect(controller.sportName, 'Run');
      expect(controller.sportType, 0);
      expect(controller.sportId, 'run');
      expect(controller.distanceM, 6000);
      expect(controller.durationSec, 2538);
      expect(controller.startedAt, DateTime.utc(2026, 12, 11, 1, 40));
      expect(controller.steps, 6120);
      expect(controller.calories, 412);
      expect(controller.avgHr, 148);
      expect(controller.maxHr, 176);
      expect(controller.splits?.map((split) => split.sec), [
        440,
        432,
        425,
        418,
        412,
        406,
      ]);
      expect(controller.splits?.map((split) => split.zone), [3, 3, 3, 4, 4, 5]);
      expect(controller.zones.map((zone) => (zone.zone, zone.sec)), [
        (1, 185),
        (2, 545),
        (3, 965),
        (4, 605),
        (5, 185),
      ]);
      expect(controller.trainingLoad, isNull);
      expect(controller.hrDropBpm, isNull);
      expect(controller.compareToLast, isNull);
      expect(controller.intensityLabel, isNull);
      expect(controller.elevationGainM, isNull);
      expect(controller.noteSlot, 'workouts.summary.notSaved');
      expect(controller.note, 'negative split');
      verifyNever(() => harness.readActivities.fetchDetail(any()));
      verify(() => harness.readNotes.fetchDay('2026-12-11')).called(1);
    });

    test('a retry that succeeds reloads the served summary', () async {
      final harness = WorkoutSummaryHarness.local(
        servedId: 'act_saved',
        detail: workoutSummaryDetail(id: 'act_saved'),
      );
      final controller = await _opened(harness);
      expect(controller.state, WorkoutSummaryState.notSaved);

      await controller.retryUpload();
      await pumpEventQueue();

      expect(controller.state, WorkoutSummaryState.run);
      expect(controller.detail.value?.id, 'act_saved');
      expect(controller.localClientId, isNotNull);
      expect(harness.recorder!.notSaved.value, isFalse);
      expect(harness.recorder!.current?.session.id, 'act_saved');
      verify(() => harness.readActivities.fetchDetail('act_saved')).called(1);
    });

    test('a retry that fails stays in the not-saved state', () async {
      final harness = WorkoutSummaryHarness.local(uploadFails: true);
      final controller = await _loaded(harness);
      final local = controller.detail.value;

      await controller.retryUpload();

      expect(controller.state, WorkoutSummaryState.notSaved);
      expect(controller.detail.value, same(local));
      expect(harness.recorder!.notSaved.value, isTrue);
      verifyNever(() => harness.readActivities.fetchDetail(any()));
    });

    test('the phone copy stays until the server copy is read', () async {
      final gate = Completer<ActivityDetail>();
      final harness = WorkoutSummaryHarness.local(
        notSaved: false,
        servedId: 'act_saved',
      )..detailGate = gate;
      final controller = await _opened(harness);
      expect(controller.state, WorkoutSummaryState.saving);
      expect(controller.canDelete, isFalse);
      final local = controller.detail.value;

      await harness.recorder!.push();
      await pumpEventQueue();
      expect(controller.detail.value, same(local));

      gate.complete(workoutSummaryDetail(id: 'act_saved'));
      await pumpEventQueue();
      expect(controller.state, WorkoutSummaryState.run);
      expect(controller.detail.value?.id, 'act_saved');
      expect(controller.canDelete, isTrue);
    });

    test('a background upload that fails turns saving to not saved', () async {
      final harness = WorkoutSummaryHarness.local(
        notSaved: false,
        uploadFails: true,
      );
      final controller = await _opened(harness);

      await harness.recorder!.push();

      expect(controller.state, WorkoutSummaryState.notSaved);
    });

    test('a server copy that cannot be read can be retried', () async {
      final harness = WorkoutSummaryHarness.local(
        notSaved: false,
        servedId: 'act_saved',
        detail: workoutSummaryDetail(id: 'act_saved'),
      )..detailFail = true;
      final controller = await _opened(harness);

      await harness.recorder!.push();
      await pumpEventQueue();
      expect(controller.state, WorkoutSummaryState.failed);
      expect(controller.detail.value, isNotNull);

      harness.detailFail = false;
      await controller.load();
      expect(controller.state, WorkoutSummaryState.run);
    });

    test('opening after the upload landed reads the server copy', () async {
      final harness = WorkoutSummaryHarness.local(
        notSaved: false,
        servedId: 'act_saved',
        detail: workoutSummaryDetail(id: 'act_saved'),
      );
      await harness.recorder!.push();

      final controller = await _opened(harness);

      expect(controller.state, WorkoutSummaryState.run);
      verify(() => harness.readActivities.fetchDetail('act_saved')).called(1);
    });

    test('a local copy with no recorder data shows the failed frame', () async {
      final harness = WorkoutSummaryHarness(
        localClientId: 'w_missing',
        detailFail: true,
      );
      final controller = await _loaded(harness);

      expect(controller.state, WorkoutSummaryState.failed);
    });
  });

  group('phone sport id', () {
    test(
      'title and mind family come from the catalog sport with sportType 0',
      () async {
        final controller = await _loaded(
          WorkoutSummaryHarness(
            detail: workoutSummaryDetail(
              sportType: 0,
              sportName: '',
              sportId: 'yoga',
              distanceM: null,
            ),
          ),
        );

        expect(controller.sportName, 'Yoga');
        expect(controller.state, WorkoutSummaryState.mind);
      },
    );

    test(
      'an elliptical reports its catalog title and indoor cardio family',
      () async {
        final controller = await _loaded(
          WorkoutSummaryHarness(
            detail: workoutSummaryDetail(
              sportType: 0,
              sportName: '',
              sportId: 'elliptical',
              distanceM: 0,
            ),
          ),
        );

        expect(controller.sportName, 'Elliptical');
        expect(controller.state, WorkoutSummaryState.run);
        expect(controller.sportFamily?.name, 'indoorCardio');
      },
    );
  });
}
