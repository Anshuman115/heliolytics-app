import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/modules/workouts/controllers/workout_zone_feedback.dart';

import '../../../support/haptics_support.dart';
import '../../../support/hr_zones_support.dart';
import '../../live_glance/live_glance_test_support.dart';

final DateTime _start = DateTime.utc(2026, 12, 11, 9);

DateTime _at(int seconds) => _start.add(Duration(seconds: seconds));

/// Bpm in zones 3 and 4 of [testHrZoneProfile].
const int _zone3 = 140;
const int _zone4 = 152;

void main() {
  late List<String> felt;
  late WorkoutZoneFeedback feedback;

  setUp(() {
    felt = recordHaptics();
    feedback = WorkoutZoneFeedback();
    addTearDown(feedback.dispose);
  });

  void samples(int? zone, int from, int to) {
    for (var second = from; second <= to; second++) {
      feedback.sample(zone, _at(second));
    }
  }

  group('samples', () {
    test('the first zone is silent however long it holds', () {
      samples(3, 0, 60);
      expect(felt, isEmpty);
    });

    test('a new zone is silent at 9 s and felt once at 10 s', () {
      samples(3, 0, 5);
      samples(4, 6, 15);
      expect(felt, isEmpty);

      samples(4, 16, 16);
      expect(felt, [lightTick]);

      samples(4, 17, 60);
      expect(felt, [lightTick]);
    });

    test('jitter around a boundary never adds up', () {
      samples(3, 0, 0);
      for (var second = 1; second < 60; second++) {
        feedback.sample(second.isEven ? 3 : 4, _at(second));
      }
      expect(felt, isEmpty);
    });

    test('a third zone starts its own count', () {
      samples(3, 0, 0);
      samples(4, 1, 9);
      samples(5, 10, 19);
      expect(felt, isEmpty);
      samples(5, 20, 20);
      expect(felt, [lightTick]);
    });

    test('going back is felt once it settles too', () {
      samples(3, 0, 0);
      samples(4, 1, 11);
      samples(3, 12, 22);
      expect(felt, [lightTick, lightTick]);
    });

    test('a repeated sample adds no time', () {
      samples(3, 0, 0);
      for (var i = 0; i < 20; i++) {
        feedback.sample(4, _at(1));
      }
      expect(felt, isEmpty);
    });

    test('a missing zone, a long gap or an earlier time starts over', () {
      samples(3, 0, 0);
      samples(4, 1, 9);
      samples(null, 10, 10);
      samples(4, 11, 30);
      expect(felt, isEmpty);

      feedback.reset();
      samples(3, 0, 0);
      samples(4, 1, 1);
      samples(4, 12, 30);
      expect(felt, isEmpty);

      feedback.reset();
      samples(3, 100, 100);
      samples(4, 0, 30);
      expect(felt, isEmpty);
    });

    test('a reset forgets the settled and the waiting zone', () {
      samples(3, 0, 0);
      samples(4, 1, 10);
      feedback.reset();
      samples(4, 11, 40);
      expect(felt, isEmpty);
    });
  });

  group('a live page', () {
    final running = glanceRecording();
    late WorkoutRecording current;

    setUp(() {
      current = running;
      Get.routing.current = '';
      addTearDown(() => Get.routing.current = '');
    });

    void live(
      int bpm,
      int from,
      int to, {
      LiveHrPhase phase = LiveHrPhase.fresh,
    }) {
      for (var second = from; second <= to; second++) {
        feedback.onLive(
          LiveHrState(phase: phase, bpm: bpm, sampledAt: _at(second)),
          current,
        );
      }
    }

    test('a settled zone change is felt once', () {
      live(_zone3, 0, 0);
      live(_zone4, 1, 30);
      expect(felt, [lightTick]);
    });

    test('a stale reading or a lost strap starts over', () {
      for (final phase in [LiveHrPhase.stale, LiveHrPhase.idle]) {
        feedback.reset();
        live(_zone3, 0, 0);
        live(_zone4, 1, 9);
        live(_zone4, 9, 9, phase: phase);
        live(_zone4, 10, 30);
        expect(felt, isEmpty, reason: phase.name);
      }
    });

    test('a pause starts over, even between two samples', () {
      live(_zone3, 0, 0);
      live(_zone4, 1, 9);
      feedback.onRecording(glanceRecording(state: WorkoutSessionState.paused));
      feedback.onRecording(running);
      live(_zone4, 10, 40);
      expect(felt, isEmpty);
    });

    test('a paused workout feels nothing', () {
      current = glanceRecording(state: WorkoutSessionState.paused);
      live(_zone3, 0, 0);
      live(_zone4, 1, 30);
      expect(felt, isEmpty);
    });

    test('another workout or new zones start over', () {
      for (final next in [
        glanceRecording(elapsedSec: 60),
        running.copyWith(
          zones: const HrZoneProfile(maxHr: 184, source: MaxHrSource.manual),
        ),
      ]) {
        current = running;
        feedback.reset();
        live(_zone3, 0, 0);
        live(_zone4, 1, 9);
        current = next;
        live(_zone4, 10, 40);
        expect(felt, isEmpty);
      }
    });

    test('leaving the app starts over and coming back replays nothing', () {
      live(_zone3, 0, 0);
      live(_zone4, 1, 9);
      moveAppTo(AppLifecycleState.inactive);
      moveAppTo(AppLifecycleState.resumed);
      live(_zone4, 10, 40);
      expect(felt, isEmpty);

      moveAppTo(AppLifecycleState.inactive);
      live(_zone3, 41, 60);
      moveAppTo(AppLifecycleState.resumed);
      live(_zone3, 61, 90);
      expect(felt, isEmpty);
    });

    test('a page under another one feels nothing', () {
      live(_zone3, 0, 0);
      live(_zone4, 1, 9);
      Get.routing.current = '/other';
      live(_zone4, 10, 30);
      Get.routing.current = '';
      live(_zone4, 31, 60);
      expect(felt, isEmpty);
    });
  });
}
