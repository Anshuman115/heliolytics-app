import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/band_alerts_config.dart';
import 'package:heliolytics/data/models/band_alerts_readiness.dart';
import 'package:heliolytics/data/models/band_alerts_runtime.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';

/// The Y3 Band alerts states OpenPencil draws, in manifest order.
enum BandAlertsPageState {
  /// The service is still reading the saved switch and the permissions.
  bootstrapping,

  /// The switch is off and two or more setup gates are closed.
  offSetupRequired,

  /// The switch is off and every setup gate passes.
  offReady,

  /// Alerts are on and the strap link is forwarding.
  onConnected,

  /// Alerts are on and the strap link is opening.
  onConnecting,

  /// Alerts are on and the strap is not reachable.
  disconnected,

  /// Alerts are on and wait while a sync holds the strap.
  paused,

  /// The switch is off with one gate closed, or on but blocked by one.
  enableBlocked,

  /// Calls are forwarded and no app is allowed.
  callsOnly,

  /// Calls forwarding is off and no app is allowed, so nothing can buzz.
  forwardOffNoApps,
}

/// The Y4 Allowed apps states OpenPencil draws.
enum AllowedAppsState {
  /// No suggested app is allowed.
  none,

  /// Some, but not all, suggested apps are allowed.
  some,

  /// Every suggested app is allowed.
  all,
}

/// Strap › Y3 Band alerts and Y4 Allowed apps: one controller for both rows,
/// because both read the same [BandAlertsService] state.
///
/// The page draws what the services hold; this class only names the states,
/// counts the gates and sends the user's writes through the service, which
/// owns the saved intent and runs strap work one call at a time.
class BandAlertsController extends GetxController {
  BandAlertsController({
    required BandAlertsService alerts,
    required BandSessionService band,
  }) : _alerts = alerts,
       _band = band;

  final BandAlertsService _alerts;
  final BandSessionService _band;

  /// The load state of this page's own read. A failed read keeps the last
  /// service state; [load] again retries it.
  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// The writes in flight, one per action key, so a second tap of the same
  /// action shares the open call instead of sending it twice.
  final Map<String, Future<void>> _writes = <String, Future<void>>{};

  /// Counts loads so a slower permission read cannot replace a newer one.
  int _generation = 0;

  BandAlertsState get alerts => _alerts.alerts.value;

  BandAlertsConfig get config => alerts.config;

  bool get enabled => config.enabled;

  bool get forwardCalls => config.forwardCalls;

  bool get callsOnly => config.callsOnly;

  /// The setup checklist rows for the current config, granted or not.
  List<BandAlertsReadinessItem> get checklist =>
      alerts.readiness.checklist(config);

  int get gateCount => checklist.length;

  int get grantedGates => checklist.where((item) => item.granted).length;

  int get missingGates => gateCount - grantedGates;

  /// The call pattern stored for incoming calls.
  VibrationPattern get callPattern => _alerts.callPattern.current;

  /// The vibration pattern of one allowed app.
  VibrationPattern patternFor(String packageId) =>
      _alerts.appPatterns.patternFor(packageId);

  /// The apps OpenPencil lists as suggested, in its order.
  Iterable<String> get suggestedPackages => bandAlertsSuggestedApps.keys;

  bool isSelected(String packageId) =>
      config.allowedPackages.contains(packageId);

  /// The allowed apps among the suggested ones; other packages are kept but
  /// not counted, because OpenPencil only draws the suggested list.
  int get selectedApps => suggestedPackages.where(isSelected).length;

  /// True while the strap link is open or opening.
  bool get linkUp =>
      _band.snapshot.value.isConnected ||
      _band.snapshot.value.isConnecting ||
      _band.connectPhase.value != null;

  /// The Y3 state OpenPencil draws. The first match wins:
  /// 1. the service is still reading its saved switch and permissions,
  /// 2. the switch is off, calls are not forwarded and no app is allowed
  ///    (nothing to forward),
  /// 3. the switch is off: two or more missing gates, exactly one, or none,
  /// 4. the switch is on: calls only, a blocked gate, forwarding, paused for
  ///    a sync, the link opening, or the strap out of reach.
  BandAlertsPageState get pageState {
    final state = alerts;
    if (state.isLoading) return BandAlertsPageState.bootstrapping;
    final current = state.config;
    if (!current.enabled) {
      if (!current.forwardCalls && current.allowedPackages.isEmpty) {
        return BandAlertsPageState.forwardOffNoApps;
      }
      final missing = missingGates;
      if (missing >= 2) return BandAlertsPageState.offSetupRequired;
      if (missing == 1) return BandAlertsPageState.enableBlocked;
      return BandAlertsPageState.offReady;
    }
    if (current.callsOnly) return BandAlertsPageState.callsOnly;
    return switch (bandAlertsRunState(
      runtime: state.runtime,
      linkUp: linkUp,
    )) {
      BandAlertsRunState.forwarding => BandAlertsPageState.onConnected,
      BandAlertsRunState.actionNeeded => BandAlertsPageState.enableBlocked,
      BandAlertsRunState.connecting => BandAlertsPageState.onConnecting,
      BandAlertsRunState.disconnected => BandAlertsPageState.disconnected,
      BandAlertsRunState.paused => BandAlertsPageState.paused,
    };
  }

  /// The Y4 state OpenPencil draws, from the allowed suggested apps:
  /// 0 is none, all 8 are all, anything between is some.
  AllowedAppsState get appsState {
    final count = selectedApps;
    if (count == 0) return AllowedAppsState.none;
    if (count == bandAlertsSuggestedApps.length) return AllowedAppsState.all;
    return AllowedAppsState.some;
  }

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  @override
  void onClose() {
    _generation++;
    super.onClose();
  }

  /// Starts the alert service if nothing did, then rechecks the phone's
  /// permissions, which change outside the app (Android settings), and marks
  /// the page ready. A failure keeps the last service state and only changes
  /// [status]; [load] again retries it.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    _alerts.start();
    try {
      await _alerts.refreshReadiness();
      if (generation != _generation) return;
      // Access granted in Android settings while the page was closed: the
      // saved runtime still says blocked, so re-evaluate once without a toggle.
      if (enabled &&
          missingGates == 0 &&
          alerts.runtime == BandAlertsRuntime.actionNeeded) {
        await _alerts.retry();
        if (generation != _generation) return;
      }
      status.value = LoadStatus.ready;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'Band alerts permission read failed',
        tag: 'band_alerts',
        error: error,
      );
      status.value = LoadStatus.failed;
    }
  }

  /// Saves the master switch. A second tap while it is saving shares the open
  /// call.
  Future<void> setEnabled(bool value) =>
      _write('enabled', () => _alerts.setEnabled(value).then((_) {}));

  /// Saves the calls forwarding choice.
  Future<void> setForwardCalls(bool value) =>
      _write('forwardCalls', () => _alerts.setForwardCalls(value));

  /// Saves the calls only choice.
  Future<void> setCallsOnly(bool value) =>
      _write('callsOnly', () => _alerts.setCallsOnly(value));

  /// Allows or removes one app.
  Future<void> togglePackage(String packageId, bool selected) => _write(
    'package:$packageId',
    () => _alerts.togglePackage(packageId, selected),
  );

  /// Asks the phone for the missing permissions.
  Future<void> requestPermissions() =>
      _write('permissions', () => _alerts.requestPermissions());

  /// Tries forwarding again after a failure.
  Future<void> retry() => _write('retry', () => _alerts.retry());

  Future<void> _write(String key, Future<void> Function() action) {
    final open = _writes[key];
    if (open != null) return open;
    // A block body, not an arrow: whenComplete waits on a future its
    // callback returns, and the removed entry is this very call.
    final call = _guard(action).whenComplete(() {
      _writes.remove(key);
    });
    _writes[key] = call;
    return call;
  }

  /// A failed write is logged and keeps the saved state; the service keeps
  /// the user's intent and reports what it could not do, and another tap
  /// sends the same write again.
  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      AppLogger.instance.log(
        'Band alerts write failed',
        tag: 'band_alerts',
        error: error,
      );
    }
  }
}
