import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/strap_hr_alerts.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/hr_alerts/strap_hr_alerts_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/strap_hr_alerts/controllers/strap_hr_alerts_controller.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockBandSessionService extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class MockSyncOrchestratorService extends Mock
    with _ServiceLifecycle
    implements SyncOrchestratorService {}

class MockStrapHrAlertsService extends Mock
    with _ServiceLifecycle
    implements StrapHrAlertsService {}

/// 14:30 IST on 11 December 2026.
final DateTime hrAlertsNow = DateTime.utc(2026, 12, 11, 9);

/// The settings the Pen thresholds frame draws.
const StrapHrAlerts hrAlertsSettings = StrapHrAlerts(
  bandMinBpm: 40,
  bandMaxBpm: 200,
  lowBpm: 45,
  highBpm: 150,
  measuringInterval: HrMeasuringInterval.continuous,
);

const BandSessionSnapshot linked = BandSessionSnapshot(
  linkState: BandLinkState.connected,
);

const BandSessionSnapshot unlinked = BandSessionSnapshot();

bool _fallbacksRegistered = false;

/// Registers the fallback values the settings stubs match on.
void _registerFallbacks() {
  if (_fallbacksRegistered) return;
  _fallbacksRegistered = true;
  registerFallbackValue(hrAlertsSettings);
}

/// The services one Heart-rate alerts test runs against, with live values.
class HrAlertsFixture {
  HrAlertsFixture({
    BandSessionSnapshot bandState = linked,
    StrapHrAlerts? settingsValue,
    this.readError,
    DateTime? readAt,
  }) : bandRx = Rx<BandSessionSnapshot>(bandState),
       settings = settingsValue ?? hrAlertsSettings,
       readAt = readAt ?? hrAlertsNow {
    _registerFallbacks();
    when(() => band.snapshot).thenReturn(bandRx);
    when(() => sync.connect()).thenAnswer((call) async {
      connectCalls++;
      final gate = connectCompleter;
      if (gate != null) return gate.future;
      return const SyncNothingNew();
    });
    when(() => hrAlerts.fetch()).thenAnswer((_) async {
      fetchCalls++;
      final gate = fetchCompleter;
      if (gate != null) return gate.future;
      final error = readError;
      if (error != null) throw error;
      return settings;
    });
    when(() => hrAlerts.save(any())).thenAnswer((call) async {
      final draft = call.positionalArguments.first as StrapHrAlerts;
      saves.add(draft);
      final gate = saveGate;
      if (gate != null) await gate.future;
      final error = saveError;
      if (error != null) throw error;
      currentSettings = draft;
      return draft;
    });
  }

  final MockStrapHrAlertsService hrAlerts = MockStrapHrAlertsService();
  final MockBandSessionService band = MockBandSessionService();
  final MockSyncOrchestratorService sync = MockSyncOrchestratorService();
  final Rx<BandSessionSnapshot> bandRx;
  final StrapHrAlerts settings;
  Object? readError;
  final DateTime readAt;
  late StrapHrAlerts currentSettings = settings;
  int fetchCalls = 0;
  int connectCalls = 0;
  Object? saveError;
  Completer<StrapHrAlerts>? fetchCompleter;
  Completer<SyncRunOutcome>? connectCompleter;
  Completer<void>? saveGate;
  final List<StrapHrAlerts> saves = [];

  late final StrapHrAlertsController controller = StrapHrAlertsController(
    hrAlerts: hrAlerts,
    band: band,
    sync: sync,
    now: () => readAt,
  );

  /// Registers this fixture's controller over its services.
  StrapHrAlertsController put() {
    Get.put(controller);
    return controller;
  }
}
