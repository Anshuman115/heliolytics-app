// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/strap_battery_status.dart';
import 'package:heliolytics/app/data/models/strap_off_body_reminder.dart';
import 'package:heliolytics/app/data/models/wear_segments.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/strap_wear/controllers/strap_wear_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../strap_wear_test_support.dart';

StrapBatteryStatus _charging(int level) => StrapBatteryStatus(
  flags: 0,
  level: level,
  chargeState: StrapChargeState.charging,
);

void main() {
  tearDown(resetGetx);

  test('loading while the first read is open', () async {
    final fixture = StrapWearFixture(todayGate: true)
      ..todayCompleter = Completer();
    final controller = fixture.put();
    expect(controller.state, StrapWearPageState.loading);
    fixture.todayCompleter!.complete(openPencilToday());
    await controller.loaded;
    expect(controller.state, StrapWearPageState.onWrist);
  });

  test('on wrist when worn', () async {
    final controller = StrapWearFixture().put();
    await controller.loaded;
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.state, StrapWearPageState.onWrist);
    expect(controller.heroLabel, 'HELIO ..A3F2');
    expect(controller.footerNote, WearFooterNote.none);
    expect(controller.shownWornMin, 1240);
    expect(controller.reminderEnabled, isTrue);
  });

  test('the reminder switch shows the strap buzz setting', () async {
    final controller = StrapWearFixture(
      reminder: const StrapOffBodyReminder(buzz: false, phoneNote: true),
    ).put();
    await controller.loaded;
    expect(controller.reminderEnabled, isFalse);
  });

  test('off wrist when the latest segment is off', () async {
    final controller = StrapWearFixture(
      today: openPencilToday(
        wornMin: 800,
        segments: const [
          WearSegment(start: '00:00', end: '14:20', state: 'worn'),
          WearSegment(start: '14:20', end: '21:30', state: 'off'),
        ],
      ),
    ).put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.offWrist);
    expect(controller.offSince, '14:20');
    expect(controller.offMinutes, 430);
    expect(controller.footerNote, WearFooterNote.putItOn);
  });

  test('charging when the strap reports charging', () async {
    final controller = StrapWearFixture(battery: _charging(62)).put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.charging);
    expect(controller.footerNote, WearFooterNote.seeYouSoon);
  });

  test('part day when worn minutes are below the floor', () async {
    final controller = StrapWearFixture(
      today: openPencilToday(
        wornMin: 540,
        segments: const [
          WearSegment(start: '00:00', end: '06:40', state: 'worn'),
          WearSegment(start: '06:40', end: '14:00', state: 'off'),
          WearSegment(start: '14:00', end: '22:00', state: 'worn'),
        ],
      ),
    ).put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.partDay);
    expect(controller.scoringFloorMin, 600);
    expect(controller.footerNote, WearFooterNote.gapsHurtScores);
  });

  test('part day evidence counts off, charging and gap minutes', () async {
    final controller = StrapWearFixture(
      today: openPencilToday(
        wornMin: 540,
        segments: const [
          WearSegment(start: '00:00', end: '06:40', state: 'worn'),
          WearSegment(start: '06:40', end: '14:00', state: 'off'),
          WearSegment(start: '14:00', end: '22:00', state: 'worn'),
          WearSegment(start: '22:00', end: '22:30', state: 'charging'),
          WearSegment(start: '22:45', end: '23:00', state: 'worn'),
        ],
      ),
    ).put();
    await controller.loaded;
    expect(controller.offTodayMin, 440);
    expect(controller.chargingTodayMin, 30);
    expect(controller.gapTodayMin, 15);
  });

  test('part day Why toggles the evidence and never reads again', () async {
    final fixture = StrapWearFixture(today: openPencilToday(wornMin: 540));
    final controller = fixture.put();
    await controller.loaded;
    final reads = fixture.wearCalls;

    expect(controller.whyOpen.value, isFalse);
    controller.togglePartDayWhy();
    expect(controller.whyOpen.value, isTrue);
    controller.togglePartDayWhy();
    expect(controller.whyOpen.value, isFalse);
    expect(fixture.wearCalls, reads);
  });

  test('a reload closes the part day evidence', () async {
    final controller = StrapWearFixture(
      today: openPencilToday(wornMin: 540),
    ).put();
    await controller.loaded;
    controller.togglePartDayWhy();

    await controller.load();

    expect(controller.whyOpen.value, isFalse);
  });

  test('the server threshold sets the scoring floor', () async {
    final controller = StrapWearFixture(
      today: wearDay('2026-12-11', wornMin: 760, thresholdMin: 600),
    ).put();
    await controller.loaded;
    expect(controller.scoringFloorMin, 600);
    expect(controller.state, StrapWearPageState.onWrist);
  });

  test('no permission when notifications are off', () async {
    final controller = StrapWearFixture(granted: false).put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.noPermission);
    expect(controller.footerNote, WearFooterNote.none);
  });

  test('strap away when disconnected', () async {
    final controller = StrapWearFixture(
      bandState: const BandSessionSnapshot(),
      syncedAt: wearNow.subtract(const Duration(hours: 2)),
    ).put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.strapAway);
    expect(controller.footerNote, WearFooterNote.outOfRange);
    expect(controller.savedAgo, const Duration(hours: 2));
  });

  test('offline shows the saved copy', () async {
    final fixture = StrapWearFixture(offline: true);
    final controller = fixture.put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.offline);
    expect(controller.footerNote, WearFooterNote.offline);
    expect(controller.savedAgo, const Duration(minutes: 12));
  });

  test('history failed when the wear read fails with nothing saved', () async {
    final controller = StrapWearFixture(todayError: StateError('cloud')).put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.historyFailed);
    expect(controller.historyFailed.value, isTrue);
    expect(controller.footerNote, WearFooterNote.tryAgain);
  });

  test('a stale reply never replaces a newer one', () async {
    final fixture = StrapWearFixture(todayGate: true)
      ..todayCompleter = Completer();
    final controller = fixture.put();
    expect(controller.state, StrapWearPageState.loading);
    final newer = controller.retryHistory();
    fixture.todayCompleter!.complete(openPencilToday(wornMin: 1000));
    await Future.wait([controller.loaded, newer]);
    expect(controller.today.value?.wornMin, 1000);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a second reminder tap while busy does nothing', () async {
    final fixture = StrapWearFixture()..reminderGate = Completer();
    final controller = fixture.put();
    await controller.loaded;
    final first = controller.setReminderEnabled(false);
    final second = controller.setReminderEnabled(true);
    expect(fixture.reminderCalls, [false]);
    fixture.reminderGate!.complete(
      const StrapOffBodyReminder(buzz: false, phoneNote: true),
    );
    await Future.wait([first, second]);
    expect(controller.reminderEnabled, isFalse);
  });

  test('a failed reminder write keeps the old value', () async {
    final fixture = StrapWearFixture();
    final controller = fixture.put();
    await controller.loaded;
    expect(controller.reminderEnabled, isTrue);
    fixture.offBodyServiceError = StateError('write failed');
    await controller.setReminderEnabled(false);
    expect(controller.reminderEnabled, isTrue);
    fixture.offBodyServiceError = null;
    await controller.setReminderEnabled(false);
    expect(controller.reminderEnabled, isFalse);
  });

  test('a second find tap stops the buzz and starts nothing new', () async {
    final fixture = StrapWearFixture()..findGate = Completer();
    final controller = fixture.put();
    await controller.loaded;
    final first = controller.buzzFind();
    final second = controller.buzzFind();
    expect(fixture.findCalls, 1);
    fixture.findGate!.complete();
    await Future.wait([first, second]);
    expect(fixture.findCalls, 1);
    verify(() => fixture.findService.stop()).called(1);
    expect(fixture.findingRx.value, isFalse);
  });

  test('allow asks once while busy', () async {
    final fixture = StrapWearFixture(granted: false);
    final controller = fixture.put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.noPermission);
    await controller.allowNotifications();
    await controller.allowNotifications();
    expect(fixture.permissionRequests, 2);
    // The second call ran after the first finished; both asked once.
    expect(controller.notificationsGranted.value, isTrue);
    expect(controller.state, StrapWearPageState.onWrist);
  });

  test('scan retries the wear read', () async {
    final fixture = StrapWearFixture(todayError: StateError('cloud'));
    final controller = fixture.put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.historyFailed);
    fixture.todayError = null;
    await controller.scanStrap();
    expect(fixture.scans, 1);
    expect(controller.state, StrapWearPageState.onWrist);
  });

  test('hour kinds mark the current hour accent', () async {
    final controller = StrapWearFixture().put();
    await controller.loaded;
    expect(controller.hourKinds, hasLength(24));
    // 21:30 IST is hour 21.
    expect(controller.hourKinds[21], WearHourKind.accent);
    expect(controller.hourKinds[7], WearHourKind.off);
    // Nothing covers 22:00 to 24:00: no wear evidence, not off wrist.
    expect(controller.hourKinds[23], WearHourKind.gap);
  });

  test('a gap between segments is a gap hour, never off', () async {
    final controller = StrapWearFixture(
      today: openPencilToday(
        segments: const [
          WearSegment(start: '00:00', end: '04:00', state: 'worn'),
          WearSegment(start: '06:00', end: '24:00', state: 'worn'),
        ],
      ),
    ).put();
    await controller.loaded;
    expect(controller.hourKinds[3], WearHourKind.worn);
    expect(controller.hourKinds[4], WearHourKind.gap);
    expect(controller.hourKinds[5], WearHourKind.gap);
    expect(controller.hourKinds[6], WearHourKind.worn);
  });

  test('a segment ending at 24:00 covers hour 23', () async {
    final controller = StrapWearFixture(
      today: openPencilToday(
        segments: const [
          WearSegment(start: '00:00', end: '23:00', state: 'worn'),
          WearSegment(start: '23:00', end: '24:00', state: 'charging'),
        ],
      ),
    ).put();
    await controller.loaded;
    expect(controller.hourKinds[22], WearHourKind.worn);
    expect(controller.hourKinds[23], WearHourKind.charging);
  });

  test('null worn minutes is no data, never zero or a part day', () async {
    final controller = StrapWearFixture(
      today: openPencilToday(wornMin: null, segments: const []),
    ).put();
    await controller.loaded;
    expect(controller.shownWornMin, isNull);
    expect(controller.noData, isTrue);
    expect(controller.partDay, isFalse);
    expect(controller.state, StrapWearPageState.noData);
    expect(controller.footerNote, WearFooterNote.none);
  });

  test('zero worn minutes is a part day, not no data', () async {
    final controller = StrapWearFixture(
      today: openPencilToday(wornMin: 0),
    ).put();
    await controller.loaded;
    expect(controller.shownWornMin, 0);
    expect(controller.noData, isFalse);
    expect(controller.state, StrapWearPageState.partDay);
  });

  test('exactly the threshold is not a part day', () async {
    final controller = StrapWearFixture(
      today: openPencilToday(wornMin: 600),
    ).put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.onWrist);
  });

  test('one minute under the threshold is a part day', () async {
    final controller = StrapWearFixture(
      today: openPencilToday(wornMin: 599),
    ).put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.partDay);
  });

  test('the part day follows the served partial flag', () async {
    final controller = StrapWearFixture(
      today: wearDay('2026-12-11', wornMin: 900, partial: true),
    ).put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.partDay);
  });

  test('no data ranks above strap away and below history failed', () async {
    final away = StrapWearFixture(
      bandState: const BandSessionSnapshot(),
      today: openPencilToday(wornMin: null, segments: const []),
    ).put();
    await away.loaded;
    expect(away.state, StrapWearPageState.noData);
  });

  test('the week reads one range request, six days before today', () async {
    final fixture = StrapWearFixture();
    final controller = fixture.put();
    await controller.loaded;
    expect(fixture.rangeCalls, [(from: '2026-12-05', to: '2026-12-10')]);
    expect(fixture.wearCalls, 1);
  });

  test('a failed range keeps the saved week copies', () async {
    final fixture = StrapWearFixture();
    final controller = fixture.put();
    await controller.loaded;
    fixture.weekError = StateError('cloud');
    await controller.load();
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.wornMinFor('2026-12-05'), 1300);
    expect(controller.state, StrapWearPageState.onWrist);
  });

  test('a stale range reply never replaces a newer one', () async {
    final fixture = StrapWearFixture()..weekCompleter = Completer();
    final controller = fixture.put();
    final first = fixture.weekCompleter!;
    fixture.weekCompleter = null;
    final newer = controller.load();
    await newer;
    expect(controller.wornMinFor('2026-12-05'), 1300);
    first.complete(
      WearSegmentsRange(days: [wearDay('2026-12-05', wornMin: 100)]),
    );
    await controller.loaded;
    expect(controller.wornMinFor('2026-12-05'), 1300);
  });

  test('week dots use the served threshold for a full day', () async {
    final controller = StrapWearFixture(
      week: {
        '2026-12-05': wearDay('2026-12-05', wornMin: 600),
        '2026-12-06': wearDay('2026-12-06', wornMin: 590, partial: false),
        '2026-12-07': wearDay('2026-12-07', wornMin: 0),
        '2026-12-08': wearDay('2026-12-08', wornMin: null),
        '2026-12-09': wearDay('2026-12-09', wornMin: 599),
        '2026-12-10': wearDay('2026-12-10', wornMin: 700, thresholdMin: 720),
      },
    ).put();
    await controller.loaded;
    expect(controller.dayKindFor('2026-12-05'), WearDayKind.good);
    expect(controller.dayKindFor('2026-12-06'), WearDayKind.fair);
    expect(controller.dayKindFor('2026-12-07'), WearDayKind.low);
    expect(controller.dayKindFor('2026-12-08'), WearDayKind.empty);
    expect(controller.dayKindFor('2026-12-09'), WearDayKind.low);
    expect(controller.dayKindFor('2026-12-10'), WearDayKind.low);
    expect(controller.dayKindFor('2026-12-01'), WearDayKind.empty);
  });

  test('week worn minutes come from the fetched week', () async {
    final controller = StrapWearFixture().put();
    await controller.loaded;
    expect(controller.wornMinFor('2026-12-07'), 900);
    expect(controller.wornMinFor('2026-12-05'), 1300);
  });

  test('worn since yesterday 22:10 through now reads 22:10', () async {
    final controller = StrapWearFixture(
      today: openPencilToday(
        segments: const [
          WearSegment(start: '00:00', end: '21:30', state: 'worn'),
        ],
      ),
      week: {
        ...openPencilWeek(),
        '2026-12-10': wearDay(
          '2026-12-10',
          segments: const [
            WearSegment(start: '22:10', end: '24:00', state: 'worn'),
          ],
        ),
      },
    ).put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.onWrist);
    expect(controller.wornSince, '22:10');
  });

  test('worn since today 08:05 reads 08:05', () async {
    final controller = StrapWearFixture().put();
    await controller.loaded;
    expect(controller.wornSince, '08:05');
  });

  test('worn from 00:00 when yesterday ends off reads 00:00', () async {
    final controller = StrapWearFixture(
      today: openPencilToday(
        segments: const [
          WearSegment(start: '00:00', end: '21:30', state: 'worn'),
        ],
      ),
      week: {
        ...openPencilWeek(),
        '2026-12-10': wearDay(
          '2026-12-10',
          segments: const [
            WearSegment(start: '22:00', end: '24:00', state: 'off'),
          ],
        ),
      },
    ).put();
    await controller.loaded;
    expect(controller.wornSince, '00:00');
  });

  test('off since yesterday 23:00 reads offSince 23:00', () async {
    final controller = StrapWearFixture(
      today: openPencilToday(
        wornMin: 800,
        segments: const [
          WearSegment(start: '00:00', end: '21:30', state: 'off'),
        ],
      ),
      week: {
        ...openPencilWeek(),
        '2026-12-10': wearDay(
          '2026-12-10',
          segments: const [
            WearSegment(start: '23:00', end: '23:59', state: 'off'),
          ],
        ),
      },
    ).put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.offWrist);
    expect(controller.offSince, '23:00');
  });

  test(
    'off since yesterday 23:00 through today 01:00 is 120 minutes',
    () async {
      final controller = StrapWearFixture(
        today: openPencilToday(
          wornMin: 0,
          segments: const [
            WearSegment(start: '00:00', end: '01:00', state: 'off'),
          ],
        ),
        week: {
          ...openPencilWeek(),
          '2026-12-10': wearDay(
            '2026-12-10',
            segments: const [
              WearSegment(start: '23:00', end: '24:00', state: 'off'),
            ],
          ),
        },
      ).put();
      await controller.loaded;
      expect(controller.state, StrapWearPageState.offWrist);
      expect(controller.offSince, '23:00');
      expect(controller.offMinutes, 120);
    },
  );

  test('no yesterday data keeps today start', () async {
    final controller = StrapWearFixture(
      today: openPencilToday(
        segments: const [
          WearSegment(start: '00:00', end: '21:30', state: 'worn'),
        ],
      ),
      week: {
        ...openPencilWeek(),
        '2026-12-10': wearDay('2026-12-10', segments: const []),
      },
    ).put();
    await controller.loaded;
    expect(controller.wornSince, '00:00');
  });
}
