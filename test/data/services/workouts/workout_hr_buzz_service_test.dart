import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/models/workout_setup.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/workout_hr_buzz_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/workouts/workout_setup_storage.dart';

import '../../../support/hr_zones_support.dart';
import '../../../support/memory_settings.dart';
import '../../../support/scripted_strap.dart';

final _start = DateTime.utc(2026, 12, 24, 15);

WorkoutRecording _workout(WorkoutSessionState state) => WorkoutRecording(
  session: WorkoutSession(
    sportId: 'badminton',
    sportFamily: WorkoutSportFamily.games,
    state: state,
    startedAt: _start,
    elapsedSec: 0,
  ),
  zones: testHrZoneProfile,
  gpsAccuracyM: null,
  findingGps: false,
  autoPauseAfter: const Duration(minutes: 8),
  stillSince: null,
  estimateDistanceM: 0,
  estimatePaceSecPerKm: 0,
  avgPaceSecPerKm: null,
  avgBpm: null,
  kcal: null,
);

void main() {
  late ScriptedLink link;
  late ScriptedBand band;
  late Rx<LiveHrState> live;
  late Rx<WorkoutRecording?> recording;
  late WorkoutSetupStorage setups;
  late WorkoutHrBuzzService service;
  var second = 0;

  setUp(() async {
    second = 0;
    link = ScriptedLink((_) => null);
    band = ScriptedBand(link);
    live = Rx(const LiveHrState());
    recording = Rxn(_workout(WorkoutSessionState.recording));
    setups = WorkoutSetupStorage(testSettings);
    await setups.save('badminton', const WorkoutSetup(buzzAbove: 160));
    service = WorkoutHrBuzzService(
      band: band,
      live: live,
      recording: recording,
      setups: setups,
    );
  });

  tearDown(() => service.onClose());

  Future<void> beat(int bpm, {int seconds = 1, LiveHrPhase? phase}) async {
    for (var i = 0; i < seconds; i++) {
      live.value = LiveHrState(
        phase: phase ?? LiveHrPhase.fresh,
        bpm: bpm,
        sampledAt: _start.add(Duration(seconds: second++)),
      );
      await pumpEventQueue();
    }
  }

  test('one crossing gives one buzz, the next one another', () async {
    await beat(161, seconds: 10);
    expect(link.sent, isEmpty);
    await beat(161, seconds: 60);
    expect(link.sent, hasLength(1));

    await beat(160);
    await beat(170, seconds: 11);
    expect(link.sent, hasLength(2));
  });

  test('a rate moving around the limit does not buzz', () async {
    for (var i = 0; i < 10; i++) {
      await beat(165, seconds: 5);
      await beat(159);
    }
    expect(link.sent, isEmpty);
  });

  test('a pause and an old reading start the ten seconds again', () async {
    await beat(170, seconds: 8);
    recording.value = _workout(WorkoutSessionState.paused);
    await beat(170, seconds: 20);
    expect(link.sent, isEmpty);

    recording.value = _workout(WorkoutSessionState.recording);
    await beat(170, seconds: 8);
    await beat(170, phase: LiveHrPhase.stale);
    await beat(170, seconds: 8);
    expect(link.sent, isEmpty);
  });

  test('without a limit nothing buzzes', () async {
    await setups.save('badminton', const WorkoutSetup());
    await beat(190, seconds: 30);
    expect(link.sent, isEmpty);
  });

  test('a buzz the strap missed is sent when it is back', () async {
    band.away = true;
    await beat(170, seconds: 15);
    band.away = false;
    await beat(170, seconds: 5);
    expect(link.sent, hasLength(1));
  });
}
