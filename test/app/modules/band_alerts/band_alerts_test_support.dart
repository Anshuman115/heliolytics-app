import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/band_alerts_config.dart';
import 'package:heliolytics/app/data/models/band_alerts_readiness.dart';
import 'package:heliolytics/app/data/models/band_alerts_runtime.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/band_alerts/controllers/band_alerts_controller.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockBandAlertsService extends Mock
    with _ServiceLifecycle
    implements BandAlertsService {}

class MockBandSessionService extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class MockAppPatterns extends Mock implements BandAlertsAppPatterns {}

class MockCallPattern extends Mock implements BandAlertsCallPattern {}

/// Every gate granted, so a config with a forwarding target is ready.
const BandAlertsReadiness readyGates = BandAlertsReadiness(
  notificationListenerGranted: true,
  phoneStateGranted: true,
  postNotificationsGranted: true,
);

/// Every gate closed.
const BandAlertsReadiness noGates = BandAlertsReadiness();

/// One gate closed: the notification permission (OpenPencil 06 draws 3 of 4).
const BandAlertsReadiness oneGateMissing = BandAlertsReadiness(
  notificationListenerGranted: true,
  phoneStateGranted: true,
);

/// A saved state with the given config and runtime, after loading.
BandAlertsState stateWith({
  BandAlertsConfig config = const BandAlertsConfig(),
  BandAlertsReadiness readiness = readyGates,
  BandAlertsRuntime runtime = BandAlertsRuntime.off,
  bool isLoading = false,
}) => BandAlertsState(
  config: config,
  readiness: readiness,
  runtime: runtime,
  isLoading: isLoading,
);

/// One Band alerts fixture: a mocked service pair with live Rx values and the
/// controller under test.
class BandAlertsFixture {
  BandAlertsFixture({
    BandAlertsState? alerts,
    BandSessionSnapshot link = const BandSessionSnapshot(),
    BandConnectPhase? phase,
  }) : alertsRx = Rx<BandAlertsState>(alerts ?? stateWith()),
       snapshotRx = Rx<BandSessionSnapshot>(link),
       phaseRx = Rx<BandConnectPhase?>(phase) {
    when(() => this.alerts.alerts).thenReturn(alertsRx);
    when(() => band.snapshot).thenReturn(snapshotRx);
    when(() => band.connectPhase).thenReturn(phaseRx);
    when(() => this.alerts.start()).thenReturn(null);
    when(
      () => this.alerts.refreshReadiness(),
    ).thenAnswer((_) => refresh.future);
    when(() => this.alerts.setEnabled(any())).thenAnswer((_) {
      setEnabledCalls++;
      return enabledCall.future;
    });
    when(() => this.alerts.setForwardCalls(any())).thenAnswer((_) async {});
    when(() => this.alerts.setCallsOnly(any())).thenAnswer((_) async {});
    when(
      () => this.alerts.togglePackage(any(), any()),
    ).thenAnswer((_) => toggleGate.future);
    when(
      () => this.alerts.requestPermissions(),
    ).thenAnswer((_) => permissionsGate.future);
    when(() => this.alerts.retry()).thenAnswer((_) => retryGate.future);
    when(() => this.alerts.callPattern).thenReturn(callPattern);
    when(() => this.alerts.appPatterns).thenReturn(appPatterns);
    when(
      () => appPatterns.patternFor(any()),
    ).thenReturn(VibrationSlot.appAlerts.defaultPattern);
    when(() => appPatterns.ensureLoaded()).thenAnswer((_) async {});
    when(() => callPattern.ensureLoaded()).thenAnswer((_) async {});
    when(
      () => callPattern.current,
    ).thenReturn(VibrationSlot.incomingCall.defaultPattern);
  }

  final MockBandAlertsService alerts = MockBandAlertsService();
  final MockBandSessionService band = MockBandSessionService();
  final MockAppPatterns appPatterns = MockAppPatterns();
  final MockCallPattern callPattern = MockCallPattern();
  final Rx<BandAlertsState> alertsRx;
  final Rx<BandSessionSnapshot> snapshotRx;
  final Rx<BandConnectPhase?> phaseRx;

  /// The permission recheck the controller awaits on load.
  Completer<void> refresh = Completer<void>()..complete();

  /// The open enabled write, until a test completes it.
  Completer<bool> enabledCall = Completer<bool>()..complete(true);
  int setEnabledCalls = 0;

  /// The open write gates a view test completes after its double tap.
  Completer<void> toggleGate = Completer<void>()..complete();
  Completer<void> permissionsGate = Completer<void>()..complete();
  Completer<void> retryGate = Completer<void>()..complete();

  BandAlertsController put() {
    final controller = BandAlertsController(alerts: alerts, band: band);
    Get.put(controller);
    return controller;
  }

  /// Registers the mocked services the pattern binding finds, without
  /// replacing the band alerts controller [put] registered.
  void putServicesOnly() {
    Get.put<BandAlertsService>(alerts);
    Get.put<BandSessionService>(band);
  }
}
