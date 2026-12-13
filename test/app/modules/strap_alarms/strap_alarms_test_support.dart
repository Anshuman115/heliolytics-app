import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/strap_alarm_slots.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/app/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/strap_alarms/controllers/strap_alarms_controller.dart';

class MockSleepService extends Mock implements SleepService {}

class MockBandSessionService extends Mock implements BandSessionService {}

class MockSyncOrchestratorService extends Mock
    implements SyncOrchestratorService {}

class MockStrapAlarmService extends Mock implements StrapAlarmService {}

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

/// The three slots the Pen list frame draws, the wake buzz first.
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

/// The services one Alarms test runs against, with live values.
class AlarmsFixture {
  AlarmsFixture({BandSessionSnapshot bandState = linked, this.store})
    : bandRx = Rx<BandSessionSnapshot>(bandState) {
    when(() => band.snapshot).thenReturn(bandRx);
    when(() => sync.connect()).thenAnswer((_) async => const SyncNothingNew());
    when(() => alarms.fetch()).thenAnswer((_) async => alarmSlots);
  }

  final MockSleepService sleep = MockSleepService();
  final MockBandSessionService band = MockBandSessionService();
  final MockSyncOrchestratorService sync = MockSyncOrchestratorService();
  final MockStrapAlarmService alarms = MockStrapAlarmService();
  final AuthKeyStore? store;
  final Rx<BandSessionSnapshot> bandRx;
  late final WakeBuzzStorage settings = WakeBuzzStorage(
    store ?? MemoryKeyStore(),
  );
  late final StrapAlarmsController controller = StrapAlarmsController(
    sleep: sleep,
    settings: settings,
    alarms: alarms,
    band: band,
    sync: sync,
    now: () => alarmsNow,
  );
}
