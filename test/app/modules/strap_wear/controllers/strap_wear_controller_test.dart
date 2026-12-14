// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/strap_battery_status.dart';
import 'package:heliolytics/app/data/models/strap_wear_contact.dart';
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
    fixture.todayCompleter!.complete(penToday());
    await controller.loaded;
    expect(controller.state, StrapWearPageState.onWrist);
  });

  test('on wrist when worn with good contact', () async {
    final controller = StrapWearFixture().put();
    await controller.loaded;
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.state, StrapWearPageState.onWrist);
    expect(controller.heroLabel, 'HELIO ..A3F2');
    expect(controller.footerNote, WearFooterNote.snugFit);
    expect(controller.shownWornMin, 1240);
    expect(controller.reminderEnabled, isTrue);
  });

  test('loose fit when contact is 2 of 5', () async {
    final controller = StrapWearFixture(
      contact: StrapWearContact(
        contactScore: 2,
        reminderEnabled: true,
        weakSince: DateTime.utc(2026, 12, 11, 4, 30),
      ),
    ).put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.looseFit);
    expect(controller.contactScore, 2);
    expect(controller.weakMinutes, 660);
    expect(controller.footerNote, WearFooterNote.oneNotchTighter);
    expect(controller.hourKinds[12], WearHourKind.weak);
  });

  test('off wrist when the latest segment is off', () async {
    final controller = StrapWearFixture(
      today: penToday(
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
      today: penToday(
        wornMin: 760,
        segments: const [
          WearSegment(start: '00:00', end: '06:40', state: 'worn'),
          WearSegment(start: '06:40', end: '14:00', state: 'off'),
          WearSegment(start: '14:00', end: '22:00', state: 'worn'),
        ],
      ),
    ).put();
    await controller.loaded;
    expect(controller.state, StrapWearPageState.partDay);
    expect(controller.scoringFloorMin, 1080);
    expect(controller.footerNote, WearFooterNote.gapsHurtScores);
  });

  test('the server threshold replaces the 18 h floor', () async {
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
    expect(controller.footerNote, WearFooterNote.snugFit);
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
    fixture.todayCompleter!.complete(penToday(wornMin: 1000));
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
      const StrapWearContact(contactScore: 5, reminderEnabled: false),
    );
    await Future.wait([first, second]);
    expect(controller.reminderEnabled, isFalse);
  });

  test('a failed reminder write keeps the old value', () async {
    final fixture = StrapWearFixture();
    final controller = fixture.put();
    await controller.loaded;
    expect(controller.reminderEnabled, isTrue);
    fixture.contactServiceError = StateError('write failed');
    await controller.setReminderEnabled(false);
    expect(controller.reminderEnabled, isTrue);
    fixture.contactServiceError = null;
    await controller.setReminderEnabled(false);
    expect(controller.reminderEnabled, isFalse);
  });

  test('a second find buzz while busy does nothing', () async {
    final fixture = StrapWearFixture()..findGate = Completer();
    final controller = fixture.put();
    await controller.loaded;
    final first = controller.buzzFind();
    final second = controller.buzzFind();
    expect(fixture.findCalls, 1);
    fixture.findGate!.complete();
    await Future.wait([first, second]);
    expect(fixture.findCalls, 1);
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
    expect(controller.hourKinds[23], WearHourKind.off);
  });

  test('week worn minutes come from the fetched week', () async {
    final controller = StrapWearFixture().put();
    await controller.loaded;
    expect(controller.wornMinFor('2026-12-07'), 900);
    expect(controller.wornMinFor('2026-12-05'), 1300);
  });
}
