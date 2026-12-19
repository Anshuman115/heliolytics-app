import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/strap_alarms/controllers/strap_alarms_controller.dart';

export '../../../support/fake_alarm_strap.dart' show AlarmsBand;
import '../../../support/fake_alarm_strap.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockSyncOrchestratorService extends Mock
    with _ServiceLifecycle
    implements SyncOrchestratorService {}

/// 14:30 IST on 11 December 2026.
final DateTime alarmsNow = DateTime.utc(2026, 12, 11, 9);

const BandSessionSnapshot linked = BandSessionSnapshot(
  linkState: BandLinkState.connected,
);

const BandSessionSnapshot unlinked = BandSessionSnapshot();

/// A strap alarm to seed: time, repeat mask and whether it is on.
typedef AlarmSeed = ({int hour, int minute, int mask, bool enabled});

const int weekdaysMask = 0x1F;
const int weekendMask = 0x60;

/// The three alarms the OpenPencil list frame draws: 06:30 on weekdays, 08:00
/// on weekends and 14:20 on Monday and Wednesday, off.
const List<AlarmSeed> alarmSeeds = [
  (hour: 6, minute: 30, mask: weekdaysMask, enabled: true),
  (hour: 8, minute: 0, mask: weekendMask, enabled: true),
  (hour: 14, minute: 20, mask: 0x05, enabled: false),
];

/// The same alarms with every switch off.
final List<AlarmSeed> allOffSeeds = [
  for (final seed in alarmSeeds)
    (hour: seed.hour, minute: seed.minute, mask: seed.mask, enabled: false),
];

/// The services one Alarms test runs against: the real alarm service over a
/// strap that emulates endpoint 0x000F.
class AlarmsFixture {
  AlarmsFixture({
    BandSessionSnapshot bandState = linked,
    List<AlarmSeed> seeds = alarmSeeds,
    FakeAlarmStrap? strapOverride,
    DateTime? readAt,
    DateTime? readStamp,
    bool unreadable = false,
  }) : strap = strapOverride ?? FakeAlarmStrap(),
       readAt = readAt ?? alarmsNow {
    for (var i = 0; i < seeds.length; i++) {
      final seed = seeds[i];
      strap.put(
        i,
        hour: seed.hour,
        minute: seed.minute,
        mask: seed.mask,
        flags: seed.enabled ? 0x04 : 0x00,
      );
    }
    if (unreadable) strap.silentLists = 1000;
    band = AlarmsBand(strap, bandState);
    alarms = StrapAlarmService(band: band, now: () => this.readAt, log: (_) {});
    when(() => sync.manualSync()).thenAnswer((_) async {
      connectCalls++;
      final gate = connectCompleter;
      if (gate != null) return gate.future;
      return const SyncNothingNew();
    });
    controller = StrapAlarmsController(
      alarms: alarms,
      band: band,
      sync: sync,
      now: () => this.readAt,
    );
  }

  final FakeAlarmStrap strap;
  final DateTime readAt;
  late final AlarmsBand band;
  late final StrapAlarmService alarms;
  late final StrapAlarmsController controller;
  final MockSyncOrchestratorService sync = MockSyncOrchestratorService();
  Completer<SyncRunOutcome>? connectCompleter;
  int connectCalls = 0;

  Rx<BandSessionSnapshot> get bandRx => band.snapshotRx;

  /// Registers this fixture's controller over its services.
  StrapAlarmsController put() {
    Get.put(controller);
    return controller;
  }
}
