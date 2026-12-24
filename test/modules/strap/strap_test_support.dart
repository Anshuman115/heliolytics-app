import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/strap_alarm.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_settings_codec.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/strap_health_config_service.dart';
import 'package:heliolytics/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/strap/controllers/strap_controller.dart';

class MockBand extends Mock implements BandSessionService {}

class MockSync extends Mock implements SyncOrchestratorService {}

class MockHealth extends Mock implements StrapHealthConfigService {}

class MockAuth extends Mock implements AuthKeyStorage {}

class MockNotes extends Mock implements NotesService {}

class MockFind extends Mock implements FindDeviceService {}

class MockAlarms extends Mock implements StrapAlarmService {}

class MockSetupPermissions extends Mock implements SetupPermissions {}

class MockSettings extends Mock implements StrapHealthSettingsService {}

class MockDetection extends Mock implements StrapDetectionService {}

/// An alarm service double holding [list] as its last read.
MockAlarms mockAlarms([StrapAlarmList? list]) {
  final alarms = MockAlarms();
  when(() => alarms.list).thenReturn(Rxn<StrapAlarmList>(list));
  return alarms;
}

/// 14:30 IST on 11 December 2026, so the notes day is 2026-12-11.
final DateTime strapNow = DateTime.utc(2026, 12, 11, 9);

const String strapDayKey = '2026-12-11';

const BandSessionSnapshot linked = BandSessionSnapshot(
  linkState: BandLinkState.connected,
);

const BandSessionSnapshot unlinked = BandSessionSnapshot();

/// A connection attempt that did not reach the strap.
const BandSessionSnapshot unreachableBand = BandSessionSnapshot(
  linkState: BandLinkState.error,
  failure: BandFailure.unreachable,
);

StrapHealthConfigState healthReady({
  required int? reported,
  required int? choice,
  bool? allDay = true,
  StrapHealthConfigPhase phase = StrapHealthConfigPhase.ready,
}) => StrapHealthConfigState(
  phase: phase,
  config: HealthConfigSnapshot(
    version: 3,
    spo2AllDay: allDay,
    sleepBreathing: true,
    spo2LowAlert: reported,
  ),
  desired: StrapHealthDesiredState(allDay: true, lowAlert: choice),
);

StrapHealthConfigState healthPhase(StrapHealthConfigPhase phase) =>
    StrapHealthConfigState(
      phase: phase,
      desired: const StrapHealthDesiredState(allDay: true, lowAlert: 85),
    );

SyncRunSnapshot running({
  int progress = 0,
  DateTime? startedAt,
  SyncPhase phase = SyncPhase.fetching,
  SyncKind? kind,
  int kindPosition = 0,
  int kindTotal = 0,
  int pages = 0,
  int bytes = 0,
}) => SyncRunSnapshot(
  phase: phase,
  progressPct: progress,
  startedAt: startedAt ?? strapNow,
  kind: kind,
  kindPosition: kindPosition,
  kindTotal: kindTotal,
  pages: pages,
  bytes: bytes,
);

SyncRunSnapshot stopped(SyncRunOutcome outcome) =>
    SyncRunSnapshot(outcome: outcome);

/// One Strap page fixture: mocked services, live state values and the
/// controller under test.
class StrapFixture {
  StrapFixture({
    BandSessionSnapshot bandState = linked,
    SyncRunSnapshot runState = const SyncRunSnapshot(),
    StrapHealthConfigState? healthState,
    int? initialBattery = 84,
    DateTime? initialLastSyncAt,
    bool initialHasKey = true,
    bool initialHasMac = true,
    bool initialHasPendingUpload = false,
    bool initialUploadHeld = false,
    bool initialAutomaticConnectBlocked = false,
    String? initialStrapName = 'HELIO',
    String? initialStrapMac = 'AA:BB:CC:DD:A3:F2',
    String? initialNote,
    bool initialIdentityFails = false,
    bool initialBatteryFails = false,
    bool initialNotesFail = false,
    bool initialHealthLoadFails = false,
    SyncKindsSnapshot? kindsState,
  }) : bandRx = Rx<BandSessionSnapshot>(bandState),
       runRx = Rx<SyncRunSnapshot>(runState),
       kindsRx = Rx<SyncKindsSnapshot>(
         kindsState ?? SyncKindsSnapshot.initial(),
       ),
       healthRx = Rx<StrapHealthConfigState>(
         healthState ?? healthPhase(StrapHealthConfigPhase.idle),
       ),
       battery = initialBattery,
       lastSyncDoneRx = Rxn<DateTime>(initialLastSyncAt),
       hasKey = initialHasKey,
       hasMac = initialHasMac,
       hasPendingUpload = initialHasPendingUpload,
       uploadHeld = initialUploadHeld,
       automaticConnectBlocked = initialAutomaticConnectBlocked,
       strapName = initialStrapName,
       strapMac = initialStrapMac,
       note = initialNote,
       identityFails = initialIdentityFails,
       batteryFails = initialBatteryFails,
       notesFail = initialNotesFail,
       healthLoadFails = initialHealthLoadFails {
    registerFallbackValue(StrapHealthSetting.interval);
    when(() => settings.reading(any())).thenAnswer(
      (call) =>
          readings[call.positionalArguments.first] ??
          const StrapHealthNotReported(),
    );
    when(() => settings.choices(any())).thenAnswer(
      (call) => choices[call.positionalArguments.first] ?? const [],
    );
    when(() => settings.refresh()).thenAnswer((_) async {});
    when(() => settings.group).thenReturn(groupRx);
    when(
      () => settings.setSwitch(any(), any()),
    ).thenAnswer((_) async => const []);
    when(
      () => settings.setValue(any(), any()),
    ).thenAnswer((_) async => const []);
    when(() => detection.enabled).thenReturn(detectionRx);
    when(() => band.snapshot).thenReturn(bandRx);
    when(() => find.finding).thenReturn(findingRx);
    when(() => find.failure).thenReturn(findFailureRx);
    when(() => find.start()).thenAnswer((_) async {
      findingRx.value = true;
    });
    when(() => find.stop()).thenAnswer((_) async {
      findingRx.value = false;
    });
    when(
      () => band.automaticConnectBlocked,
    ).thenReturn(automaticConnectBlocked);
    when(() => sync.run).thenReturn(runRx);
    when(() => sync.kinds).thenReturn(kindsRx);
    when(() => sync.lastSyncDone).thenReturn(lastSyncDoneRx);
    when(() => sync.hasPendingUpload).thenReturn(hasPendingUpload);
    when(() => sync.uploadHeld).thenReturn(uploadHeld);
    when(() => band.batteryStatus).thenReturn(batteryStatusRx);
    when(() => health.state).thenReturn(healthRx);
    when(() => auth.hasKey()).thenAnswer((_) async => hasKey);
    when(() => auth.hasMac()).thenAnswer((_) async => hasMac);
    when(() => auth.readName()).thenAnswer((_) async => strapName);
    when(() => auth.readMac()).thenAnswer(
      (_) async => identityFails ? throw StateError('read') : strapMac,
    );
    when(() => auth.readBattery()).thenAnswer(
      (_) async => batteryFails ? throw StateError('battery') : battery,
    );

    when(() => notes.fetchDay(strapDayKey)).thenAnswer((_) async {
      if (notesFail) throw StateError('notes');
      return DayNotes(
        dayKey: strapDayKey,
        notes: note == null ? const {} : {StrapController.noteSlot: note!},
      );
    });
    when(() => health.load()).thenAnswer((_) async {
      if (healthLoadFails) throw StateError('health');
    });
    when(() => health.setAllDay(any())).thenAnswer((_) async {});
    when(() => health.setLowAlert(any())).thenAnswer((_) async {});
    when(() => sync.connect()).thenAnswer((_) async => const SyncNothingNew());
    when(() => sync.manualSync()).thenAnswer((_) async {
      if (bluetooth == BandRadioState.off) {
        return const SyncFailed(
          'Bluetooth is off. Turn it on to connect to your strap.',
          cause: SyncFailureCause.bluetoothOff,
        );
      }
      return const SyncNothingNew();
    });
    when(
      () => sync.retryLastUpload(),
    ).thenAnswer((_) async => const SyncNothingNew());
    when(() => permissions.nearbyStatus()).thenAnswer((_) async => nearby);
    when(
      () => band.bluetoothState(),
    ).thenAnswer((_) async => bluetooth ?? BandRadioState.ready);
    when(() => band.bluetoothChanges).thenAnswer((_) => radioChanges.stream);
    when(() => sync.turnBluetoothOnAndSync()).thenAnswer(
      (_) async => const SyncFailed(
        'Bluetooth is off. Turn it on to connect to your strap.',
        cause: SyncFailureCause.bluetoothOff,
      ),
    );
  }

  final MockBand band = MockBand();
  final MockSync sync = MockSync();
  final MockHealth health = MockHealth();
  final MockAuth auth = MockAuth();
  final MockNotes notes = MockNotes();
  final MockFind find = MockFind();
  final MockAlarms alarms = mockAlarms();
  final RxBool findingRx = false.obs;
  final Rxn<FindDeviceFailure> findFailureRx = Rxn<FindDeviceFailure>();

  final MockSetupPermissions permissions = MockSetupPermissions();

  final MockSettings settings = MockSettings();
  final MockDetection detection = MockDetection();

  /// The health group as last read; null before a read.
  final Rxn<StrapSettingsGroup> groupRx = Rxn<StrapSettingsGroup>();

  /// What the strap's health group reports; a setting left out is not reported.
  final RxMap<StrapHealthSetting, StrapHealthReading> readings =
      <StrapHealthSetting, StrapHealthReading>{}.obs;

  /// The strap's own choices, by setting.
  final Map<StrapHealthSetting, List<int>> choices = {
    StrapHealthSetting.lowSpo2Alert: [80, 85, 90],
  };
  final Rxn<bool> detectionRx = Rxn<bool>();

  /// What the phone says about the Nearby devices permission.
  SetupPermissionStatus nearby = SetupPermissionStatus.granted;

  /// The phone's Bluetooth state and its change stream.
  BandRadioState? bluetooth = BandRadioState.ready;
  final StreamController<BandRadioState> radioChanges =
      StreamController<BandRadioState>.broadcast();

  final Rx<BandSessionSnapshot> bandRx;
  final Rx<SyncRunSnapshot> runRx;
  final Rx<SyncKindsSnapshot> kindsRx;

  /// When the last full sync finished; null before one did.
  final Rxn<DateTime> lastSyncDoneRx;
  final Rx<StrapHealthConfigState> healthRx;

  /// What the connected strap reports; null with no live reading.
  final Rxn<StrapBatteryStatus> batteryStatusRx = Rxn<StrapBatteryStatus>();

  int? battery;
  bool hasKey;
  bool hasMac;
  bool hasPendingUpload;
  bool uploadHeld;
  bool automaticConnectBlocked;
  String? strapName;
  String? strapMac;
  String? note;
  bool identityFails;
  bool batteryFails;
  bool notesFail;
  bool healthLoadFails;

  void emitBluetooth(BandRadioState next) {
    bluetooth = next;
    radioChanges.add(next);
  }

  /// [now] is the controller's clock; it defaults to [strapNow].
  StrapController put({DateTime Function()? now}) {
    final controller = StrapController(
      band: band,
      sync: sync,
      health: health,
      auth: auth,
      notes: notes,
      find: find,
      alarms: alarms,
      permissions: permissions,
      settings: settings,
      detection: detection,
      now: now ?? () => strapNow,
    );
    Get.put(controller);
    return controller;
  }

  Future<StrapController> putAndLoad({DateTime Function()? now}) async {
    final controller = put(now: now);
    await controller.loaded;
    return controller;
  }
}
