import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/strap_alarm_slots.dart';
import 'package:heliolytics/app/data/models/strap_wake_alarm.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/app/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/strap_alarms/controllers/strap_alarms_controller.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockSleepService extends Mock
    with _ServiceLifecycle
    implements SleepService {}

class MockBandSessionService extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class MockSyncOrchestratorService extends Mock
    with _ServiceLifecycle
    implements SyncOrchestratorService {}

class MockStrapAlarmService extends Mock
    with _ServiceLifecycle
    implements StrapAlarmService {}

/// An in-memory secure store, so the alarm settings are a real
/// [WakeBuzzStorage] without platform storage.
class MemoryKeyStore implements AuthKeyStore {
  final values = <String, String>{};

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// A store whose writes fail while [fail] is true, for the save failed path.
class FailingStore implements AuthKeyStore {
  FailingStore(this._inner);

  final AuthKeyStore _inner;
  bool fail = true;

  @override
  Future<void> write(String key, String value) async {
    if (fail) throw StateError('write');
    await _inner.write(key, value);
  }

  @override
  Future<String?> read(String key) => _inner.read(key);

  @override
  Future<void> delete(String key) => _inner.delete(key);
}

/// 14:30 IST on 11 December 2026.
final DateTime alarmsNow = DateTime.utc(2026, 12, 11, 9);

/// The three slots the OpenPencil list frame draws, the wake buzz first.
const StrapAlarmSlots alarmSlots = StrapAlarmSlots(
  slots: [
    StrapAlarmSlot(
      id: 'slot-1',
      time: '06:30',
      daysMask: '1111100',
      enabled: true,
    ),
    StrapAlarmSlot(
      id: 'slot-2',
      time: '08:00',
      daysMask: '0000011',
      enabled: true,
    ),
    StrapAlarmSlot(
      id: 'slot-3',
      time: '14:20',
      daysMask: '1010000',
      enabled: false,
    ),
  ],
);

const BandSessionSnapshot linked = BandSessionSnapshot(
  linkState: BandLinkState.connected,
);

const BandSessionSnapshot unlinked = BandSessionSnapshot();

/// A wake alarm stub that reads.
const StrapWakeAlarm wakeOn = StrapWakeAlarm(enabled: true, onStrap: true);

/// The same slots with every switch off.
StrapAlarmSlots allOffSlots() => StrapAlarmSlots(
  slots: [for (final slot in alarmSlots.slots) slot.copyWith(enabled: false)],
);

/// No slots, for the empty state.
const StrapAlarmSlots noSlots = StrapAlarmSlots(slots: []);

bool _alarmsFallbacksRegistered = false;

/// Registers the fallback values the alarm service stubs match on.
void _registerAlarmsFallbacks() {
  if (_alarmsFallbacksRegistered) return;
  _alarmsFallbacksRegistered = true;
  registerFallbackValue(alarmSlots.slots.first);
  registerFallbackValue(alarmSlots);
}

/// The services one Alarms test runs against, with live values.
class AlarmsFixture {
  AlarmsFixture({
    BandSessionSnapshot bandState = linked,
    this.store,
    StrapAlarmSlots? slotsValue,
    this.readError,
    bool readGate = false,
    DateTime? readAt,
  }) : bandRx = Rx<BandSessionSnapshot>(bandState),
       slots = slotsValue ?? alarmSlots,
       readGate = readGate,
       readAt = readAt ?? alarmsNow {
    _registerAlarmsFallbacks();
    when(() => band.snapshot).thenReturn(bandRx);
    when(() => sync.connect()).thenAnswer((call) async {
      connectCalls++;
      final gate = connectCompleter;
      if (gate != null) return gate.future;
      return const SyncNothingNew();
    });
    when(() => sleep.fetchWakeAlarm()).thenAnswer((_) async {
      wakeCalls++;
      final gate = wakeCompleter;
      if (gate != null) return gate.future;
      if (readGate) return wakeCompleter!.future;
      final error = readError;
      if (error != null) throw error;
      return wakeAlarm;
    });
    when(() => alarms.fetch()).thenAnswer((_) async {
      fetchCalls++;
      final gate = slotsCompleter;
      if (gate != null) return gate.future;
      final error = readError;
      if (error != null) throw error;
      return slots;
    });
    when(() => alarms.setSlotEnabled(any(), any())).thenAnswer((call) async {
      final id = call.positionalArguments.first as String;
      final enabled = call.positionalArguments[1] as bool;
      slotWrites.add((id: id, enabled: enabled));
      final gate = slotGate;
      if (gate != null) await gate.future;
      final error = slotError;
      if (error != null) throw error;
      currentSlots = currentSlots.copyWith(
        slots: [
          for (final slot in currentSlots.slots)
            slot.id == id ? slot.copyWith(enabled: enabled) : slot,
        ],
      );
      return currentSlots;
    });
    when(() => alarms.saveSlot(any())).thenAnswer((call) async {
      final saved = call.positionalArguments.first as StrapAlarmSlot;
      slotSaves.add(saved);
      final gate = slotGate;
      if (gate != null) await gate.future;
      final error = slotError;
      if (error != null) throw error;
      currentSlots = currentSlots.copyWith(
        slots: [
          for (final slot in currentSlots.slots)
            slot.id == saved.id ? saved : slot,
        ],
      );
      return currentSlots;
    });
    when(() => alarms.deleteSlot(any())).thenAnswer((call) async {
      final id = call.positionalArguments.first as String;
      slotDeletes.add(id);
      final gate = slotGate;
      if (gate != null) await gate.future;
      final error = slotError;
      if (error != null) throw error;
      currentSlots = currentSlots.copyWith(
        slots: [
          for (final slot in currentSlots.slots)
            if (slot.id != id) slot,
        ],
      );
      return currentSlots;
    });
    when(() => alarms.deleteAll()).thenAnswer((_) async {
      deleteAllCalls++;
      final gate = slotGate;
      if (gate != null) await gate.future;
      final error = slotError;
      if (error != null) throw error;
      currentSlots = const StrapAlarmSlots(slots: []);
      return currentSlots;
    });
  }

  final MockSleepService sleep = MockSleepService();
  final MockBandSessionService band = MockBandSessionService();
  final MockSyncOrchestratorService sync = MockSyncOrchestratorService();
  final MockStrapAlarmService alarms = MockStrapAlarmService();
  final AuthKeyStore? store;
  final Rx<BandSessionSnapshot> bandRx;
  final StrapAlarmSlots slots;
  Object? readError;
  final bool readGate;
  final DateTime readAt;
  late StrapAlarmSlots currentSlots = slots;
  StrapWakeAlarm wakeAlarm = wakeOn;
  int wakeCalls = 0;
  int fetchCalls = 0;
  int connectCalls = 0;
  int deleteAllCalls = 0;
  Object? slotError;
  Completer<StrapWakeAlarm>? wakeCompleter;
  Completer<StrapAlarmSlots>? slotsCompleter;
  Completer<SyncRunOutcome>? connectCompleter;
  Completer<void>? slotGate;
  final List<({String id, bool enabled})> slotWrites = [];
  final List<StrapAlarmSlot> slotSaves = [];
  final List<String> slotDeletes = [];
  late final WakeBuzzStorage settings = WakeBuzzStorage(
    store ?? MemoryKeyStore(),
  );
  late final StrapAlarmsController controller = StrapAlarmsController(
    sleep: sleep,
    settings: settings,
    alarms: alarms,
    band: band,
    sync: sync,
    now: () => readAt,
  );

  /// Seeds the wake buzz so the first slot draws 06:30 on weekdays, on.
  Future<void> seedWake() async {
    await settings.init();
    await settings.setEnabled(true);
    await settings.setTime('06:30');
    await settings.setDaysMask('1111100');
  }

  /// Registers this fixture's controller over its services.
  StrapAlarmsController put() {
    Get.put(controller);
    return controller;
  }
}
