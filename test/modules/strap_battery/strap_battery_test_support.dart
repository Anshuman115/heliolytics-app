// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:get/get.dart';

import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/battery_history.dart';
import 'package:heliolytics/data/models/strap_battery_reminder.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/battery/battery_history_service.dart';
import 'package:heliolytics/data/services/strap/battery/strap_battery_reminder_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/strap_health_config_service.dart';
import 'package:heliolytics/modules/strap_battery/controllers/strap_battery_controller.dart';
import '../../support/band_connect_stub.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockLease extends Mock implements BandLease {}

class MockBand extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class MockHistory extends Mock
    with _ServiceLifecycle
    implements BatteryHistoryService {}

class MockAuth extends Mock with _ServiceLifecycle implements AuthKeyStorage {}

class MockHealth extends Mock
    with _ServiceLifecycle
    implements StrapHealthConfigService {}

class MockReminder extends Mock
    with _ServiceLifecycle
    implements StrapBatteryReminderService {}

/// 14:30 IST on 11 December 2026; OpenPencil draws the last sync 12 minutes earlier.
final DateTime batteryNow = DateTime.utc(2026, 12, 11, 9);
final DateTime batterySyncedAt = DateTime.utc(2026, 12, 11, 8, 48);

/// Level at 18:00 IST each day, oldest first, matching OpenPencil's loaded dots:
/// good, good, charged, good, good, good, good, fair, fair, fair, low,
/// charged, good, today.
const List<int> openPencilLevels = [
  96,
  87,
  100,
  78,
  69,
  60,
  51,
  42,
  33,
  24,
  15,
  92,
  84,
  84,
];

BatteryHistory openPencilHistory({
  double drain = 9,
  int charges = 2,
  List<int> levels = openPencilLevels,
  DateTime? lastFull,
}) => BatteryHistory(
  from: '2026-11-28',
  to: '2026-12-11',
  points: [
    for (var i = 0; i < levels.length; i++)
      BatteryHistoryPoint(
        at: DateTime.utc(2026, 11, 28 + i, 12, 30),
        level: levels[i],
        chargeState: (i == 2 || i == 11) ? 1 : 0,
      ),
  ],
  drainPerDayPct: drain,
  charges14: charges,
  lastFullChargeAt: lastFull ?? DateTime.utc(2026, 11, 28, 2, 30),
);

StrapBatteryStatus batteryStatus(
  int level, {
  StrapChargeState? charge,
  int? chargeMinutes,
  DateTime? lastChargeAt,
}) => StrapBatteryStatus(
  flags: 0,
  level: level,
  chargeState: charge,
  chargeTimeMinutes: chargeMinutes,
  lastChargeAt: lastChargeAt,
);

bool _fallbacksRegistered = false;
void _registerFallbacks() {
  if (_fallbacksRegistered) return;
  _fallbacksRegistered = true;
  registerFallbackValue(const Duration(seconds: 1));
  registerFallbackValue(BandSessionOp.none);
  registerFallbackValue(
    const BatteryHistory(from: '2026-01-01', to: '2026-01-14'),
  );
  registerFallbackValue(const StrapBatteryReminder());
}

/// One Battery fixture: mocked services with live values and the controller.
class StrapBatteryFixture {
  StrapBatteryFixture({
    BandSessionSnapshot bandState = const BandSessionSnapshot(
      linkState: BandLinkState.connected,
    ),
    StrapBatteryStatus? battery,
    int? savedLevel = 84,
    bool offline = false,
    BatteryHistory? history,
    Object? historyError,
    this.historyGate = false,
    StrapBatteryReminder? reminder,
    bool allDay = true,
    DateTime? syncedAt,
  }) : bandRx = Rx<BandSessionSnapshot>(bandState),
       batteryRx = Rxn<StrapBatteryStatus>(battery),
       historyValue = history ?? openPencilHistory(),
       historyError = historyError,
       reminderValue = reminder ?? const StrapBatteryReminder(enabled: true),
       syncedAtValue = syncedAt ?? batterySyncedAt,
       healthRx = Rx<StrapHealthConfigState>(
         StrapHealthConfigState(
           phase: StrapHealthConfigPhase.ready,
           config: HealthConfigSnapshot(
             version: 1,
             spo2AllDay: allDay,
             sleepBreathing: false,
             spo2LowAlert: 85,
           ),
         ),
       ) {
    _registerFallbacks();
    when(() => band.snapshot).thenReturn(bandRx);
    when(() => band.batteryStatus).thenReturn(batteryRx);
    stubConnectStrap(band);
    when(() => band.open(any())).thenAnswer((_) async {
      scans++;
      return MockLease();
    });
    when(() => auth.readBattery()).thenAnswer((_) async => savedLevel);
    when(() => auth.readLastFetchAt()).thenAnswer((_) async => syncedAtValue);
    when(() => auth.readName()).thenAnswer((_) async => 'Helio');
    when(() => auth.readMac()).thenAnswer((_) async => 'AA:BB:CC:DD:A3:F2');
    when(() => health.state).thenReturn(healthRx);
    when(() => health.setAllDay(any())).thenAnswer((call) async {
      allDayCalls.add(call.positionalArguments.first as bool);
      final gate = allDayGate;
      if (gate != null) await gate.future;
    });
    when(() => reminderService.fetch()).thenAnswer((_) async => reminderValue);
    when(() => reminderService.setEnabled(any())).thenAnswer((call) async {
      reminderCalls.add(call.positionalArguments.first as bool);
      final gate = reminderGate;
      if (gate != null) {
        final value = await gate.future;
        return value;
      }
      return StrapBatteryReminder(
        enabled: call.positionalArguments.first as bool,
        sentAt: reminderValue.sentAt,
      );
    });
    when(() => reminderService.setSnoozed(at: any(named: 'at'))).thenAnswer((
      call,
    ) async {
      snoozeCalls++;
      return StrapBatteryReminder(
        enabled: reminderValue.enabled,
        sentAt: call.namedArguments[#at] as DateTime,
        snoozedAt: call.namedArguments[#at] as DateTime,
      );
    });
    connectivity.offline.value = offline;
    when(
      () => historyService.fetch(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async {
      historyCalls++;
      final gate = historyCompleter;
      if (gate != null) return gate.future;
      if (historyGate) return historyCompleter!.future;
      final error = historyError;
      if (error != null) throw error;
      return historyValue;
    });
  }

  final MockBand band = MockBand();
  final MockHistory historyService = MockHistory();
  final MockAuth auth = MockAuth();
  final MockHealth health = MockHealth();
  final MockReminder reminderService = MockReminder();
  final ConnectivityState connectivity = ConnectivityState();
  final Rx<BandSessionSnapshot> bandRx;
  final Rxn<StrapBatteryStatus> batteryRx;
  final Rx<StrapHealthConfigState> healthRx;
  final BatteryHistory historyValue;
  final Object? historyError;
  final bool historyGate;
  final StrapBatteryReminder reminderValue;
  final DateTime syncedAtValue;

  int scans = 0;
  int historyCalls = 0;
  int snoozeCalls = 0;
  final List<bool> allDayCalls = [];
  final List<bool> reminderCalls = [];
  Completer<void>? allDayGate;
  Completer<StrapBatteryReminder>? reminderGate;
  Completer<BatteryHistory>? historyCompleter;

  StrapBatteryController put() {
    final controller = StrapBatteryController(
      band: band,
      history: historyService,
      auth: auth,
      connectivity: connectivity,
      health: health,
      reminder: reminderService,
      now: () => batteryNow,
    );
    Get.put(controller);
    return controller;
  }
}
