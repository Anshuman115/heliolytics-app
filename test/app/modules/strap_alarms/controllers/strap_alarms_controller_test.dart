import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/models/strap_alarm_slots.dart';
import 'package:heliolytics/app/data/models/strap_wake_alarm.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/strap_alarms/controllers/strap_alarms_controller.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../support/memory_store.dart';
import '../strap_alarms_test_support.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(alarmSlots.slots.first);
  });

  late AlarmsFixture f;

  setUp(() async {
    f = AlarmsFixture();
    await f.settings.init();
    when(() => f.sleep.fetchWakeAlarm()).thenAnswer(
      (_) async => const StrapWakeAlarm(enabled: true, onStrap: true),
    );
  });

  test('at least one alarm enabled is the list state', () async {
    await f.controller.load();
    expect(f.controller.state, StrapAlarmsPageState.list);
    expect(f.controller.strapEnabled, isTrue);
    expect(f.controller.onStrap, isTrue);
  });

  test('every alarm off is the all off state', () async {
    when(() => f.alarms.fetch()).thenAnswer(
      (_) async => StrapAlarmSlots(
        slots: [
          for (final slot in alarmSlots.slots) slot.copyWith(enabled: false),
        ],
      ),
    );
    await f.controller.load();
    expect(f.controller.state, StrapAlarmsPageState.allOff);
  });

  test('the first read is the reading state', () async {
    final pending = Completer<StrapWakeAlarm>();
    when(() => f.sleep.fetchWakeAlarm()).thenAnswer((_) => pending.future);
    final load = f.controller.load();
    expect(f.controller.state, StrapAlarmsPageState.reading);
    pending.complete(const StrapWakeAlarm(enabled: true));
    await load;
  });

  test(
    'a failed read is the read failed state and retry reads again',
    () async {
      when(() => f.sleep.fetchWakeAlarm()).thenThrow(StateError('read'));
      await f.controller.load();
      expect(f.controller.state, StrapAlarmsPageState.readFailed);

      when(
        () => f.sleep.fetchWakeAlarm(),
      ).thenAnswer((_) async => const StrapWakeAlarm(enabled: true));
      await f.controller.load();
      expect(f.controller.state, StrapAlarmsPageState.list);
    },
  );

  test('a disconnected strap with a last read is the offline state', () async {
    f = AlarmsFixture(bandState: unlinked);
    await f.settings.init();
    when(
      () => f.sleep.fetchWakeAlarm(),
    ).thenAnswer((_) async => const StrapWakeAlarm(enabled: true));
    await f.controller.load();
    expect(f.controller.state, StrapAlarmsPageState.strapOffline);
  });

  test('connect asks the strap then reads again', () async {
    f = AlarmsFixture(bandState: unlinked);
    await f.settings.init();
    when(
      () => f.sleep.fetchWakeAlarm(),
    ).thenAnswer((_) async => const StrapWakeAlarm(enabled: true));
    await f.controller.load();
    await f.controller.connect();
    verify(() => f.sync.connect()).called(1);
    verify(() => f.sleep.fetchWakeAlarm()).called(2);
    expect(f.controller.state, StrapAlarmsPageState.strapOffline);
  });

  test('the edit sheet is the add or edit state', () async {
    await f.controller.load();
    f.controller.openAlarm();
    expect(f.controller.state, StrapAlarmsPageState.addOrEdit);
    f.controller.closeAlarm();
    expect(f.controller.state, StrapAlarmsPageState.list);
  });

  test('the delete all confirmation is its own state', () async {
    await f.controller.load();
    f.controller.askDeleteAll();
    expect(f.controller.state, StrapAlarmsPageState.deleteAllConfirm);
    f.controller.cancelDeleteAll();
    expect(f.controller.state, StrapAlarmsPageState.list);
  });

  test('a landed write shows saved, then the list again', () async {
    await f.controller.load();
    final ok = await f.controller.setAlarmEnabled(true);
    expect(ok, isTrue);
    expect(f.controller.state, StrapAlarmsPageState.saved);
    expect(f.settings.enabled.value, isTrue);
    f.controller.dismissSaved();
    expect(f.controller.state, StrapAlarmsPageState.list);
  });

  test('a running write is the saving state', () async {
    await f.controller.load();
    final write = f.controller.setAlarmEnabled(true);
    expect(f.controller.state, StrapAlarmsPageState.saving);
    await write;
  });

  test('a second tap while writing is refused', () async {
    await f.controller.load();
    final first = f.controller.setAlarmEnabled(true);
    final second = await f.controller.setAlarmEnabled(false);
    expect(second, isFalse);
    await first;
    expect(f.settings.enabled.value, isTrue);
  });

  test(
    'a failed write keeps the value and retry sends the same write',
    () async {
      final failing = FailingStore(MemoryStore());
      f = AlarmsFixture(store: failing);
      await f.settings.init();
      await f.controller.load();
      final ok = await f.controller.setAlarmEnabled(true);
      expect(ok, isFalse);
      expect(f.controller.state, StrapAlarmsPageState.saveFailed);
      expect(f.settings.enabled.value, isFalse);

      failing.fail = false;
      final retried = await f.controller.retrySave();
      expect(retried, isTrue);
      expect(f.settings.enabled.value, isTrue);
    },
  );

  test('an older read never replaces a newer one', () async {
    final first = Completer<StrapWakeAlarm>();
    final second = Completer<StrapWakeAlarm>();
    var calls = 0;
    when(() => f.sleep.fetchWakeAlarm()).thenAnswer((_) {
      calls++;
      return calls == 1 ? first.future : second.future;
    });
    final slow = f.controller.load();
    final fast = f.controller.load();
    second.complete(const StrapWakeAlarm(enabled: false));
    await fast;
    first.complete(const StrapWakeAlarm(enabled: true));
    await slow;
    expect(f.controller.strapEnabled, isFalse);
  });

  test('the read age is the shared relative form', () async {
    await f.controller.load();
    expect(f.controller.readAgo, 'just now');

    var clock = alarmsNow;
    final page = StrapAlarmsController(
      sleep: f.sleep,
      settings: f.settings,
      alarms: f.alarms,
      band: f.band,
      sync: f.sync,
      now: () => clock,
    );
    await page.load();
    clock = DateTime.utc(2026, 12, 11, 11);
    expect(page.readAgo, '2h ago');
  });

  test('the phone choice is drawn from storage', () async {
    await f.settings.setTime('07:15');
    await f.settings.setDaysMask('1111100');
    await f.controller.load();
    expect(f.controller.time, '07:15');
    expect(f.controller.days, [true, true, true, true, true, false, false]);
  });

  test('delete all turns the alarm off and clears the days', () async {
    await f.settings.init();
    await f.settings.setEnabled(true);
    await f.settings.setDaysMask('1111100');
    await f.controller.load();
    await f.controller.confirmDeleteAll();
    expect(f.settings.enabled.value, isFalse);
    expect(f.settings.daysMask.value, '0000000');
  });

  test('a save stores the time and the days', () async {
    await f.controller.load();
    final ok = await f.controller.saveAlarm(time: '06:45', daysMask: '1010101');
    expect(ok, isTrue);
    expect(f.settings.time.value, '06:45');
    expect(f.settings.daysMask.value, '1010101');
  });

  test('a read over a failed link settles into the failed state', () async {
    when(() => f.sleep.fetchWakeAlarm()).thenThrow(StateError('read'));
    await f.controller.load();
    expect(f.controller.state, StrapAlarmsPageState.readFailed);
    expect(f.controller.strapEnabled, isNull);
    expect(f.controller.onStrap, isTrue);
    expect(f.controller.readAgo, isNull);
  });

  test('a link state change does not rerun the read', () async {
    await f.controller.load();
    f.bandRx.value = const BandSessionSnapshot(
      linkState: BandLinkState.error,
      failure: BandFailure.linkLost,
    );
    expect(f.controller.state, StrapAlarmsPageState.strapOffline);
    verify(() => f.sleep.fetchWakeAlarm()).called(1);
  });

  test('no alarm slot is the empty state', () async {
    when(
      () => f.alarms.fetch(),
    ).thenAnswer((_) async => const StrapAlarmSlots(slots: []));
    await f.controller.load();
    expect(f.controller.state, StrapAlarmsPageState.empty);
    expect(f.controller.slotRows, isEmpty);
  });

  test('the wake slot draws the phone choice, not the fixture', () async {
    await f.settings.setTime('07:15');
    await f.settings.setDaysMask('1111100');
    await f.controller.load();
    final rows = f.controller.slotRows;
    expect(rows, hasLength(3));
    expect(rows.first.time, '07:15');
    expect(rows.first.daysMask, '1111100');
    expect(rows[1].time, '08:00');
  });

  test('toggling a wake slot writes the phone choice', () async {
    when(
      () => f.alarms.setSlotEnabled('slot-2', any()),
    ).thenAnswer((_) async => alarmSlots);
    await f.controller.load();
    final ok = await f.controller.toggleSlot(f.controller.slotRows[1]);
    expect(ok, isTrue);
    verify(() => f.alarms.setSlotEnabled('slot-2', false)).called(1);
  });

  test('toggling the wake slot writes the phone switch', () async {
    await f.controller.load();
    final ok = await f.controller.toggleSlot(f.controller.slotRows.first);
    expect(ok, isTrue);
    expect(f.settings.enabled.value, isTrue);
    verifyNever(() => f.alarms.setSlotEnabled(any(), any()));
  });

  test('saving a slot writes it, a missing id writes nothing', () async {
    when(() => f.alarms.saveSlot(any())).thenAnswer((_) async => alarmSlots);
    await f.controller.load();
    final ok = await f.controller.saveSlot(
      id: 'slot-3',
      time: '07:00',
      daysMask: '1010101',
    );
    expect(ok, isTrue);
    final saved =
        verify(() => f.alarms.saveSlot(captureAny())).captured.single
            as StrapAlarmSlot;
    expect(saved.id, 'slot-3');
    expect(saved.time, '07:00');
    expect(saved.daysMask, '1010101');

    final missing = await f.controller.saveSlot(
      id: 'x',
      time: '07:00',
      daysMask: '1010101',
    );
    expect(missing, isFalse);
  });

  test(
    'deleting a slot leaves the alarm service, the wake slot turns off',
    () async {
      when(
        () => f.alarms.deleteSlot(any()),
      ).thenAnswer((_) async => alarmSlots);
      await f.controller.load();
      await f.controller.deleteSlot(f.controller.slotRows[2]);
      verify(() => f.alarms.deleteSlot('slot-3')).called(1);
      await f.controller.deleteSlot(f.controller.slotRows.first);
      expect(f.settings.enabled.value, isFalse);
      verifyNever(() => f.alarms.deleteSlot('slot-1'));
    },
  );

  test('delete all clears the phone choice and every slot', () async {
    when(
      () => f.alarms.deleteAll(),
    ).thenAnswer((_) async => const StrapAlarmSlots(slots: []));
    await f.settings.setEnabled(true);
    await f.controller.load();
    await f.controller.confirmDeleteAll();
    expect(f.settings.enabled.value, isFalse);
    expect(f.settings.daysMask.value, '0000000');
    verify(() => f.alarms.deleteAll()).called(1);
  });

  test(
    'a failed slot write keeps the slots and retries the same write',
    () async {
      var fail = true;
      when(() => f.alarms.setSlotEnabled('slot-2', any())).thenAnswer((
        _,
      ) async {
        if (fail) throw StateError('write');
        return alarmSlots;
      });
      await f.controller.load();
      final ok = await f.controller.toggleSlot(f.controller.slotRows[1]);
      expect(ok, isFalse);
      expect(f.controller.state, StrapAlarmsPageState.saveFailed);
      expect(f.controller.slotRows[1].enabled, isTrue);

      fail = false;
      final retried = await f.controller.retrySave();
      expect(retried, isTrue);
      verify(() => f.alarms.setSlotEnabled('slot-2', false)).called(2);
    },
  );

  test('a second slot write while one runs is refused', () async {
    final pending = Completer<StrapAlarmSlots>();
    when(
      () => f.alarms.setSlotEnabled('slot-2', any()),
    ).thenAnswer((_) => pending.future);
    await f.controller.load();
    final first = f.controller.toggleSlot(f.controller.slotRows[1]);
    final second = await f.controller.toggleSlot(f.controller.slotRows[2]);
    expect(second, isFalse);
    pending.complete(alarmSlots);
    await first;
    verifyNever(() => f.alarms.setSlotEnabled('slot-3', any()));
  });
}
