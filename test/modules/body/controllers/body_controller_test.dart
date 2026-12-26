import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/hr_detail.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/body/controllers/body_controller.dart';

import '../../../support/getx_test_helpers.dart';
import '../body_test_support.dart';

DateTime _at(int hour, int minute) =>
    DateTime.utc(2026, 11, 30, hour, minute).subtract(
      const Duration(hours: 5, minutes: 30),
    );

void main() {
  tearDown(resetGetx);

  test('starts live heart rate on open and stops it on leave', () async {
    final fixture = BodyFixture()..latest();
    fixture.put();
    await pumpEventQueue();

    expect(fixture.liveHr.starts, 1);

    resetGetx();
    expect(fixture.liveHr.stops, 1);
  });

  test('an unserved your-normal route still loads the page', () async {
    final controller =
        (BodyFixture()
              ..latest()
              ..normalUnserved = true)
            .put();
    await pumpEventQueue();

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.normal.value, isNull);
    expect(controller.hrBpm, 68);
  });

  test('latest shows the latest reading and the minute numbers', () async {
    final controller = (BodyFixture()..latest()).put();
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.latest);
    expect(controller.hrBpm, 68);
    expect(controller.latestAt, _at(14, 32));
    expect(controller.minuteAvg, 68);
    expect(controller.minuteMin, 53);
    expect(controller.minuteMax, 142);
    expect(controller.minutePointCount, 964);
    expect(controller.minuteSamples, hasLength(24));
    expect(controller.vitalReadingCount, 6);
    expect(controller.offCount, 0);
    expect(controller.strapCode, 'A3F2');
    expect(controller.batteryPercent.value, 84);
    expect(controller.syncAge?.inMinutes, 12);
    expect(controller.title, 'Mon 30 Nov');
  });

  test('live reads the running sample and its phase', () async {
    final fixture = BodyFixture()..latest();
    fixture.setLive(
      const LiveHrState(
        phase: LiveHrPhase.fresh,
        bpm: 74,
        sampledAt: null,
      ),
    );
    final controller = fixture.put();
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.live);
    expect(controller.hrBpm, 74);
  });

  test('a starting or waiting run shows connecting', () async {
    final fixture = BodyFixture()..latest();
    fixture.setLive(const LiveHrState(phase: LiveHrPhase.starting));
    final controller = fixture.put();
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.connecting);
  });

  test('a failed start keeps the latest reading', () async {
    final fixture = BodyFixture()..latest();
    fixture.setLive(
      const LiveHrState(
        phase: LiveHrPhase.idle,
        errorMessage: 'Live heart rate could not start.',
      ),
    );
    final controller = fixture.put();
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.startFailed);
    expect(controller.hrBpm, 68);
  });

  test('a lost link after a sample shows the strap-lost state', () async {
    final fixture = BodyFixture()..latest();
    fixture.setLive(
      const LiveHrState(
        phase: LiveHrPhase.fresh,
        bpm: 74,
        sampledAt: null,
      ),
    );
    final controller = fixture.put();
    await pumpEventQueue();
    expect(controller.pageState, BodyPageState.live);

    fixture.liveHr.set(
      const LiveHrState(
        phase: LiveHrPhase.idle,
        errorMessage: 'Strap disconnected. Live heart rate stopped.',
      ),
    );
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.strapLost);
  });

  test('resting reads the day resting HR when there is no sample', () async {
    final controller = (BodyFixture()..resting()).put();
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.resting);
    expect(controller.hrBpm, 54);
    expect(controller.minuteSamples, isEmpty);
    expect(controller.overnightHrv, isNotNull);
    expect(controller.overnightRhr, 54);
    expect(controller.overnightNights, 30);
  });

  test('no data counts the three readings the day still has', () async {
    final controller = (BodyFixture()..noData()).put();
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.noData);
    expect(controller.hrBpm, isNull);
    expect(controller.vitalReadingCount, 3);
    expect(controller.offCount, 0);
  });

  test('out of range counts the four signals outside their band', () async {
    final controller = (BodyFixture()..outOfRange()).put();
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.outOfRange);
    expect(controller.offCount, 4);
    expect(controller.vitalReadingCount, 6);
  });

  test('an empty day has no daily row', () async {
    final controller = (BodyFixture()..emptyDay()).put();
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.emptyDay);
  });

  test('a building baseline shows the progress state', () async {
    final controller = (BodyFixture()..baseline()).put();
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.baseline);
    expect(controller.baselineNights, 3);
    expect(controller.baselineTotal, 14);
  });

  test('a missing SpO2 reading shows the SpO2 state', () async {
    final controller = (BodyFixture()..spo2Missing()).put();
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.spo2Missing);
    expect(controller.vitalReadingCount, 5);
  });

  test('the vitals add up by the Today rule', () async {
    for (final (fixture, summary) in [
      (BodyFixture()..latest(), BodyVitalsSummary.inRange),
      (BodyFixture()..outOfRange(), BodyVitalsSummary.off),
      (BodyFixture()..spo2Missing(), BodyVitalsSummary.missing),
      (BodyFixture()..baseline(), BodyVitalsSummary.baseline),
    ]) {
      final controller = fixture.put();
      await pumpEventQueue();
      expect(controller.vitalsSummary, summary);
      final oxygen = controller.vitals.firstWhere(
        (vital) => vital.vital == BodyVital.spo2,
      );
      expect(oxygen.status, isNot(BodyVitalStatus.within));
      resetGetx();
    }
  });

  test('spot readings are their own state', () async {
    final controller = (BodyFixture()..spotReadings()).put();
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.spotReadings);
    expect(controller.spotReadings, hasLength(3));
  });

  test('an empty spot list shows the no-spot state', () async {
    final controller = (BodyFixture()..noSpotReadings()).put();
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.noSpotReadings);
    expect(controller.spotReadings, isEmpty);
  });

  test('tapping the chart asks for the ten-minute window', () async {
    final fixture = BodyFixture()..hrDetail();
    final controller = fixture.put();
    await pumpEventQueue();

    await controller.openDetailAt(_at(10, 20));
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.hrDetail);
    expect(controller.detailWindow?.points, hasLength(6));
    expect(controller.detailWindow?.maxBpm, 131);
    expect(controller.detailWindow?.minBpm, 88);

    await controller.closeDetail();
    await pumpEventQueue();
    expect(controller.pageState, BodyPageState.latest);
  });

  test('a window without points shows the not-synced state', () async {
    final fixture = BodyFixture()..hrDetail(points: false);
    final controller = fixture.put();
    await pumpEventQueue();

    await controller.openDetailAt(_at(10, 20));
    await pumpEventQueue();

    expect(controller.pageState, BodyPageState.noSecondBySecondData);
  });

  test('loading keeps the request state while the day is pending', () async {
    final controller = (BodyFixture()..loading()).put();
    await pumpEventQueue();

    expect(controller.status.value, LoadStatus.loading);
    expect(controller.pageState, BodyPageState.loading);
  });

  test('a failed request is the error state', () async {
    final controller = (BodyFixture()..error()).put();
    await pumpEventQueue();

    expect(controller.status.value, LoadStatus.failed);
    expect(controller.pageState, BodyPageState.error);
  });

  test('the day notes are fetched for the same day and read the slot', () async {
    final fixture = BodyFixture()..latest();
    final controller = fixture.put();
    await pumpEventQueue();

    verify(() => fixture.notesService.fetchDay(bodyDay)).called(1);
    expect(controller.dayNotes.value?.dayKey, bodyDay);
    expect(controller.note, 'five off');
  });

  test('a failed notes fetch leaves the note null and still loads', () async {
    final controller = (BodyFixture()..latest()..notesFail()).put();
    await pumpEventQueue();

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.pageState, BodyPageState.latest);
    expect(controller.dayNotes.value, isNull);
    expect(controller.note, isNull);
  });

  test('syncNow connects once and then reloads the day', () async {
    final fixture = BodyFixture()..emptyDay();
    final controller = fixture.put();
    await pumpEventQueue();
    var connects = 0;
    when(() => fixture.sync.manualSync()).thenAnswer((_) async {
      connects++;
      return const SyncNothingNew();
    });
    clearInteractions(fixture.metricsService);

    await controller.syncNow();

    verifyInOrder([
      () => fixture.sync.manualSync(),
      () => fixture.metricsService.fetchRange(
        from: shiftDayKey(bodyDay, -29),
        to: bodyDay,
      ),
    ]);
    expect(connects, 1);
    expect(controller.pageState, BodyPageState.emptyDay);
  });

  test('syncNow reloads the day even when connect throws', () async {
    final fixture = BodyFixture()..latest();
    final controller = fixture.put();
    await pumpEventQueue();
    when(() => fixture.sync.manualSync()).thenThrow(StateError('strap offline'));
    clearInteractions(fixture.metricsService);

    await controller.syncNow();

    verify(
      () => fixture.metricsService.fetchRange(
        from: shiftDayKey(bodyDay, -29),
        to: bodyDay,
      ),
    ).called(1);
    expect(controller.pageState, BodyPageState.latest);
  });

  test('a stale detail reply never replaces a newer one', () async {
    final fixture = BodyFixture()..hrDetail();
    final controller = fixture.put();
    await pumpEventQueue();
    final first = Completer<HrDetail>();
    final second = Completer<HrDetail>();
    var calls = 0;
    when(
      () => fixture.seriesService.fetchHrDetail(
        bodyDay,
        detailFrom: any(named: 'detailFrom'),
        detailTo: any(named: 'detailTo'),
      ),
    ).thenAnswer((_) => (calls++ == 0 ? first : second).future);

    final older = controller.openDetailAt(_at(10, 20));
    final newer = controller.closeDetail();
    second.complete(const HrDetail(latest: HrReading(bpm: 70)));
    await newer;
    first.complete(const HrDetail(latest: HrReading(bpm: 99)));
    await older;

    expect(controller.detail.value?.latest?.bpm, 70);
  });

  test('a failed window read stays in detail and says so', () async {
    final fixture = BodyFixture()..hrDetail();
    final controller = fixture.put();
    await pumpEventQueue();
    fixture.failWindow();

    await controller.openDetailAt(_at(10, 20));

    expect(controller.detailMode.value, isTrue);
    expect(controller.detailFailed.value, isTrue);
    expect(controller.detailLoading.value, isFalse);
    expect(controller.pageState, BodyPageState.noSecondBySecondData);
  });
}
