import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/models/recovery_time_summary.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/modules/activity/controllers/activity_controller.dart';

import '../../../support/getx_test_helpers.dart';
import '../views/activity_view_test_support.dart';
import '../../../support/display_prefs.dart';

void main() {
  tearDown(resetGetx);

  group('ActivityController', () {
    test(
      'a strap workout exposes its recovery hours and heart-rate drop',
      () async {
        final fixture = ActivityViewFixture()..strapRecovery();
        final controller = fixture.put();

        await controller.load();

        expect(controller.recoveryHours, 29);
        expect(controller.hrDropBpm, 37);
      },
    );

    test('the served recovery window wins over the detail hours', () async {
      final fixture = ActivityViewFixture()..strapRecovery(recoveryHours: 22);
      when(
        () => fixture.recovery.fetchDay(any()),
      ).thenAnswer((_) async => ActivityViewFixture.recoverySummaryFor(29));
      final controller = fixture.put();

      await controller.load();

      expect(controller.recoveryHours, 29);
    });

    test('null recovery and drop values stay null', () async {
      final fixture = ActivityViewFixture()
        ..strapRecovery(recoveryHours: null, hrDropBpm: null);
      final controller = fixture.put();

      await controller.load();

      expect(controller.recoveryHours, isNull);
      expect(controller.hrDropBpm, isNull);
    });

    test('a stale recovery reply never overwrites a newer load', () async {
      final fixture = ActivityViewFixture()..strapRecovery();
      final stale = Completer<RecoveryTimeSummary>();
      var calls = 0;
      when(() => fixture.recovery.fetchDay(any())).thenAnswer((_) {
        calls++;
        return calls == 1
            ? stale.future
            : Future.value(ActivityViewFixture.recoverySummaryFor(31));
      });
      final controller = fixture.put();
      await Future<void>.delayed(Duration.zero);

      await controller.load();
      expect(controller.recoveryHours, 31);

      stale.complete(ActivityViewFixture.recoverySummaryFor(12));
      await Future<void>.delayed(Duration.zero);

      expect(controller.recoveryHours, 31);
    });

    test('a recorded workout with its detail loads every part', () async {
      final fixture = ActivityViewFixture()..daily();
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, ActivityState.loaded);
      expect(controller.title, 'Outdoor Running');
      expect(controller.kind, ActivityKind.workout);
      expect(controller.spanText, '7:10\u20137:52');
      expect(controller.avgHrText, '148');
      expect(controller.durationText, '42:18');
      expect(controller.minHrText, '98');
      expect(controller.maxHrText, '176');
      expect(controller.stats.map((stat) => stat.name), [
        'max_hr',
        'min_hr',
        'kcal',
        'steps',
      ]);
      expect(controller.stats.last.value, '6,120');
      expect(controller.stats.first.unit, 'bpm');
      expect(controller.samples, hasLength(20));
    });

    test('the zone tiles are the detail zones in order', () async {
      final fixture = ActivityViewFixture()..daily();
      final controller = fixture.put();

      await controller.load();

      expect(controller.zoneTiles, hasLength(6));
      expect(controller.zoneTiles.map((tile) => tile.percentText), [
        '2%',
        '8%',
        '21%',
        '38%',
        '24%',
        '7%',
      ]);
      expect(controller.zoneTiles.map((tile) => tile.timeText), [
        '1m',
        '3m',
        '9m',
        '16m',
        '10m',
        '3m',
      ]);
      // The personal profile sets the bands, not the workout's own maximum.
      expect(controller.zoneTiles.first.rangeText, '<93');
      expect(controller.zoneTiles[1].rangeText, '93\u2013111');
      expect(controller.zoneTiles.last.rangeText, '168+');
    });

    test('the zone bands follow a custom profile', () async {
      final fixture = ActivityViewFixture()..daily();
      final controller = fixture.put(
        profile: const HrZoneProfile(
          maxHr: 200,
          source: MaxHrSource.manual,
          zoneStartsPct: [40, 55, 65, 75, 85],
        ),
      );

      await controller.load();

      expect(controller.zoneTiles.first.rangeText, '<80');
      expect(controller.zoneTiles[1].rangeText, '80\u2013109');
      expect(controller.zoneTiles.last.rangeText, '170+');
    });

    test('an empty zone stays a tile with the dim share', () async {
      final fixture = ActivityViewFixture()..yoga();
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, ActivityState.loaded);
      expect(controller.zoneTiles[3].percentText, '0%');
      expect(controller.zoneTiles[3].isEmpty, isTrue);
      expect(controller.zoneTiles[2].isEmpty, isFalse);
    });

    test('an auto session keeps its kind on the header line', () async {
      final fixture = ActivityViewFixture()..autoWalking();
      final controller = fixture.put();

      await controller.load();

      expect(controller.kind, ActivityKind.auto);
      expect(controller.title, 'Walking');
      expect(controller.state, ActivityState.loaded);
    });

    test('a phone elliptical titles from the catalog sportId', () async {
      final fixture = ActivityViewFixture()..phoneElliptical();
      final controller = fixture.put();

      await controller.load();

      expect(controller.title, 'Elliptical');
      expect(controller.sportId, 'elliptical');
      expect(controller.sportType, 0);
      expect(controller.isYoga, isFalse);
      expect(controller.state, ActivityState.loaded);
    });

    test('a phone pilates session is a mind and body layout', () async {
      final fixture = ActivityViewFixture()..phonePilates();
      final controller = fixture.put();

      await controller.load();

      expect(controller.title, 'Pilates');
      expect(controller.sportId, 'pilates');
      expect(controller.isYoga, isTrue);
    });

    test('a 12 h choice draws the workout times with am and pm', () async {
      await chooseDisplayPrefs(timeFormat: '12h');
      final fixture = ActivityViewFixture()..noDetail();
      final controller = fixture.put();

      await controller.load();

      expect(controller.startedText, '7:10 am');
      expect(controller.endedText, '7:52 am');
      expect(controller.spanText, '7:10 am\u20137:52 am');
    });

    test('a summary without a trace is the no-detail state', () async {
      final fixture = ActivityViewFixture()..noDetail();
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, ActivityState.noDetail);
      expect(controller.startedText, '07:10');
      expect(controller.endedText, '07:52');
      expect(controller.durationText, '42:18');
      expect(controller.avgHrText, '148');
      expect(controller.zoneTiles, isEmpty);
      fixture.verifyNoDetailFetch();
    });

    test('a row without a server id never asks the detail route', () async {
      final fixture = ActivityViewFixture()..noDetail();
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, ActivityState.noDetail);
      expect(controller.title, 'Outdoor Running');
      expect(controller.durationText, '42:18');
      fixture.verifyNoDetailFetch();
    });

    test('a workout without heart rate is the no-hr state', () async {
      final fixture = ActivityViewFixture()..noHr();
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, ActivityState.noHr);
      expect(controller.avgHrText, isNull);
      expect(controller.stats.first.value, '\u2014');
      expect(controller.stats.first.unit, isNull);
      expect(controller.stats[2].value, '412');
    });

    test('heart rate without zone dwell is the no-zones state', () async {
      final fixture = ActivityViewFixture()..noZones();
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, ActivityState.noZones);
      expect(controller.zoneTiles, isEmpty);
      expect(controller.avgHrText, '148');
    });

    test('no heart rate edge, calories or steps is no-key-stats', () async {
      final fixture = ActivityViewFixture()..noKeyStats();
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, ActivityState.noKeyStats);
      expect(controller.hasKeyStats, isFalse);
      expect(controller.stats.map((stat) => stat.value), [
        '\u2014',
        '\u2014',
        '\u2014',
      ]);
      expect(controller.zoneTiles, isNotEmpty);
    });

    test('a day without an activity is unavailable', () async {
      final fixture = ActivityViewFixture()..unavailable();
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, ActivityState.unavailable);
      expect(controller.selected.value, isNull);
    });

    test('a failing request is the error state', () async {
      final fixture = ActivityViewFixture()..error();
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, ActivityState.error);
    });

    test('the chart keeps only the samples inside the workout span', () async {
      final fixture = ActivityViewFixture()..daily();
      final controller = fixture.put();

      await controller.load();

      final start = controller.startedAt!;
      final end = controller.endedAt!;
      for (final sample in controller.samples) {
        expect(sample.sampledAt.isBefore(start), isFalse);
        expect(sample.sampledAt.isAfter(end), isFalse);
      }
      expect(controller.chartBounds, (98.0, 176.0));
    });

    test('the workout given to the page wins over the day list', () async {
      final fixture = ActivityViewFixture()..daily();
      final picked = ActivityMetric(
        id: 'act_09Z',
        kind: ActivityKind.workout,
        dayKey: activityDay,
        startedAt: DateTime.utc(2026, 12, 6, 12, 30),
        endedAt: DateTime.utc(2026, 12, 6, 12, 50),
        durationSec: 1200,
        sportType: 3,
        sportName: 'Walking',
        hasDetail: false,
      );
      final controller = fixture.put(activity: picked);

      await controller.load();

      expect(controller.title, 'Walking');
      expect(controller.state, ActivityState.noDetail);
      expect(controller.spanText, '18:00\u201318:20');
    });

    test('a day of auto sessions opens the first one', () async {
      final fixture = ActivityViewFixture()..autoOnly();
      final controller = fixture.put();

      await controller.load();

      expect(controller.kind, ActivityKind.auto);
      expect(controller.state, ActivityState.noDetail);
    });

    test('the note is the server line for the workout', () async {
      final fixture = ActivityViewFixture()..daily();
      final controller = fixture.put();

      await controller.load();

      expect(controller.note, 'negative split');
      fixture.verifyNotesFetched();
    });

    test(
      'a failed notes request leaves the note null and loads the screen',
      () async {
        final fixture = ActivityViewFixture()
          ..daily()
          ..failNotes(
            const ApiException(
              type: ApiFailureType.serverError,
              path: '/api/notes',
            ),
          );
        final controller = fixture.put();

        await controller.load();

        expect(controller.state, ActivityState.loaded);
        expect(controller.dayNotes.value, isNull);
        expect(controller.note, isNull);
      },
    );

    test('a failed heart-rate read keeps the page', () async {
      final fixture = ActivityViewFixture()..daily();
      fixture.failHeartRate(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/metrics/hr',
        ),
      );
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, ActivityState.loaded);
      expect(controller.samples, isEmpty);
    });

    test('a detail that fails is an error', () async {
      final fixture = ActivityViewFixture();
      final requested = ActivityMetric(
        id: 'act_01J',
        kind: ActivityKind.workout,
        dayKey: activityDay,
        startedAt: activityStart,
        endedAt: activityEnd,
        durationSec: 2538,
        sportType: 1,
        sportName: 'Outdoor Running',
        hasDetail: true,
      );
      fixture.failDetail(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/activities/act_01J',
        ),
      );
      final controller = fixture.put(activity: requested);

      await controller.load();

      expect(controller.state, ActivityState.error);
      expect(controller.detail.value, isNull);
    });

    test('a retry after an error loads the workout', () async {
      final fixture = ActivityViewFixture()..error();
      final controller = fixture.put();
      await controller.load();
      expect(controller.state, ActivityState.error);

      fixture.daily();
      await controller.load();

      expect(controller.state, ActivityState.loaded);
      expect(controller.title, 'Outdoor Running');
    });
  });
}
