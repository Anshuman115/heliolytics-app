import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/strap_alarms/controllers/strap_alarms_controller.dart';

import '../../../support/fake_alarm_strap.dart';
import '../strap_alarms_test_support.dart';

void main() {
  test('at least one alarm on is the list state', () async {
    final f = AlarmsFixture();
    await f.controller.load();

    expect(f.controller.state, StrapAlarmsPageState.list);
    expect(f.controller.alarms, hasLength(3));
  });

  test('every alarm off is the all off state', () async {
    final f = AlarmsFixture(seeds: allOffSeeds);
    await f.controller.load();

    expect(f.controller.state, StrapAlarmsPageState.allOff);
  });

  test('no alarm on the strap is the empty state, not a failure', () async {
    final f = AlarmsFixture(seeds: const []);
    await f.controller.load();

    expect(f.controller.state, StrapAlarmsPageState.empty);
  });

  test('the first read is the reading state', () async {
    final f = AlarmsFixture();
    f.strap.gate = Completer<void>();
    final load = f.controller.load();
    await Future<void>.delayed(Duration.zero);

    expect(f.controller.state, StrapAlarmsPageState.reading);
    f.strap.gate!.complete();
    await load;
    expect(f.controller.state, StrapAlarmsPageState.list);
  });

  test(
    'a first read that times out is the read failed state, never empty',
    () async {
      final f = AlarmsFixture(seeds: const [], unreadable: true);
      await f.controller.load();

      expect(f.controller.state, StrapAlarmsPageState.readFailed);
      expect(f.controller.alarms, isEmpty);
      expect(f.controller.readAgo, isNull);

      f.strap.silentLists = 0;
      await f.controller.load();
      expect(f.controller.state, StrapAlarmsPageState.empty);
    },
  );

  test('a failed refresh keeps the last read as the offline state', () async {
    final f = AlarmsFixture();
    await f.controller.load();
    f.strap.silentLists = 1;

    await f.controller.load();

    expect(f.controller.state, StrapAlarmsPageState.strapOffline);
    expect(f.controller.alarms, hasLength(3));
  });

  test('a disconnected strap with a last read is the offline state', () async {
    final f = AlarmsFixture();
    await f.controller.load();
    f.bandRx.value = unlinked;

    expect(f.controller.state, StrapAlarmsPageState.strapOffline);
  });

  test('a link state change does not read again', () async {
    final f = AlarmsFixture();
    await f.controller.load();
    final lists = f.strap.opcodeCount(0x09);
    f.bandRx.value = const BandSessionSnapshot(
      linkState: BandLinkState.error,
      failure: BandFailure.linkLost,
    );

    expect(f.strap.opcodeCount(0x09), lists);
  });

  test('connect asks the strap then reads again', () async {
    final f = AlarmsFixture(bandState: unlinked);
    await f.controller.load();
    final lists = f.strap.opcodeCount(0x09);

    await f.controller.connect();

    expect(f.connectCalls, 1);
    expect(f.strap.opcodeCount(0x09), greaterThan(lists));
  });

  test('the edit sheet is the add or edit state', () async {
    final f = AlarmsFixture();
    await f.controller.load();
    f.controller.openAlarm();
    expect(f.controller.state, StrapAlarmsPageState.addOrEdit);
    f.controller.closeAlarm();
    expect(f.controller.state, StrapAlarmsPageState.list);
  });

  test('the delete all confirmation is its own state', () async {
    final f = AlarmsFixture();
    await f.controller.load();
    f.controller.askDeleteAll();
    expect(f.controller.state, StrapAlarmsPageState.deleteAllConfirm);
    f.controller.cancelDeleteAll();
    expect(f.controller.state, StrapAlarmsPageState.list);
  });

  test('a toggle writes the enabled bit and shows saved', () async {
    final f = AlarmsFixture();
    await f.controller.load();

    final ok = await f.controller.toggleAlarm(f.controller.alarms[1]);

    expect(ok, isTrue);
    expect(f.controller.state, StrapAlarmsPageState.saved);
    expect(f.controller.alarms[1].enabled, isFalse);
    expect(f.band.holdsEnded, 1);
    expect(hexOf(f.strap.writes.single), '07 01 00 01 08 00 60 00 00 00 01 00');
    f.controller.dismissSaved();
    expect(f.controller.state, StrapAlarmsPageState.list);
  });

  test(
    'a running write is the saving state and a second tap is refused',
    () async {
      final f = AlarmsFixture();
      await f.controller.load();
      f.strap.gate = Completer<void>();

      final first = f.controller.toggleAlarm(f.controller.alarms[1]);
      expect(f.controller.state, StrapAlarmsPageState.saving);
      final second = await f.controller.toggleAlarm(f.controller.alarms[2]);
      expect(second, isFalse);
      f.strap.gate!.complete();
      await first;

      expect(f.strap.writes, hasLength(1));
    },
  );

  test(
    'a refused write is the save failed state and retry sends it again',
    () async {
      final f = AlarmsFixture();
      await f.controller.load();
      f.strap.writeStatus = 2;

      final ok = await f.controller.toggleAlarm(f.controller.alarms[1]);
      expect(ok, isFalse);
      expect(f.controller.state, StrapAlarmsPageState.saveFailed);
      expect(f.controller.alarms[1].enabled, isTrue);

      f.strap.writeStatus = 1;
      final retried = await f.controller.retrySave();
      expect(retried, isTrue);
      expect(f.controller.alarms[1].enabled, isFalse);
    },
  );

  test('a new sheet starts without the last failed save', () async {
    final f = AlarmsFixture();
    await f.controller.load();
    f.strap.writeStatus = 2;
    await f.controller.toggleAlarm(f.controller.alarms[1]);

    f.controller.openAlarm();

    expect(f.controller.state, StrapAlarmsPageState.addOrEdit);
    expect(await f.controller.retrySave(), isFalse);
  });

  test('a new alarm is added in the first free slot', () async {
    final f = AlarmsFixture();
    await f.controller.load();

    final ok = await f.controller.saveAlarm(time: '06:45', daysMask: '1010101');

    expect(ok, isTrue);
    expect(f.controller.lastSavedIndex.value, 3);
    expect(f.controller.alarms.map((alarm) => alarm.time), contains('06:45'));
  });

  test('a retry after a lost add reply does not add a second alarm', () async {
    final f = AlarmsFixture(seeds: const []);
    await f.controller.load();
    f.strap
      ..loseReplyTo.add(0x03)
      ..silentListsAfterNextWrite = 1;

    final first = await f.controller.saveAlarm(
      time: '07:30',
      daysMask: '1111100',
    );
    expect(first, isFalse);
    expect(f.controller.state, StrapAlarmsPageState.saveFailed);

    final retried = await f.controller.retrySave();

    expect(retried, isTrue);
    expect(f.strap.opcodeCount(0x03), 1);
    expect(f.controller.alarms, hasLength(1));
  });

  test(
    'an edit keeps the strap\'s own repeat mask when the days are unchanged',
    () async {
      final f = AlarmsFixture(seeds: const []);
      f.strap.put(0, mask: 0x80, hour: 7, minute: 0);
      await f.controller.load();

      final ok = await f.controller.saveAlarm(
        index: 0,
        time: '07:15',
        daysMask: f.controller.alarms.first.daysMask,
      );

      expect(ok, isTrue);
      expect(f.controller.alarms.first.repeatMask, 0x80);
      expect(f.controller.alarms.first.time, '07:15');
    },
  );

  test('an edit of the days rewrites the repeat mask', () async {
    final f = AlarmsFixture();
    await f.controller.load();

    await f.controller.saveAlarm(index: 0, time: '06:30', daysMask: '1000001');

    expect(f.controller.alarms.first.repeatMask, 0x41);
  });

  test('delete removes one alarm and delete all removes every alarm', () async {
    final f = AlarmsFixture();
    await f.controller.load();

    await f.controller.deleteAlarm(f.controller.alarms.first);
    expect(f.controller.alarms, hasLength(2));

    await f.controller.confirmDeleteAll();
    expect(f.controller.alarms, isEmpty);
    expect(f.controller.state, StrapAlarmsPageState.saved);
  });

  test('the read age is the shared relative form', () async {
    final f = AlarmsFixture();
    await f.controller.load();
    expect(f.controller.readAgo, 'just now');
  });
}
