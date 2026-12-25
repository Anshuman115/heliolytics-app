import 'dart:async';

import 'package:get/get.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_app_patterns_storage.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_call_pattern_storage.dart';
import 'package:heliolytics/data/models/band_alerts_config.dart';
import 'package:heliolytics/data/models/band_alerts_runtime.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_forwarder.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_init.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_permissions.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_platform.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_prefs_storage.dart';
import 'package:heliolytics/data/models/band_alerts_readiness.dart';
import 'package:heliolytics/data/models/notification_caps.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/link/strap_yielder.dart';
import 'package:heliolytics/data/services/strap/phone_alert_options_service.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';

class BandAlertsState {
  final BandAlertsConfig config;
  final BandAlertsReadiness readiness;

  /// What alerts are doing now. Never changes [config]'s saved choice.
  final BandAlertsRuntime runtime;
  final bool isLoading;
  final String? errorMessage;
  final String? lastForwardStatus;

  const BandAlertsState({
    this.config = const BandAlertsConfig(),
    this.readiness = const BandAlertsReadiness(),
    this.runtime = BandAlertsRuntime.off,
    this.isLoading = true,
    this.errorMessage,
    this.lastForwardStatus,
  });

  bool get isReady => readiness.isReadyFor(config);
  bool get isForwarding => runtime == BandAlertsRuntime.forwarding;

  BandAlertsState copyWith({
    BandAlertsConfig? config,
    BandAlertsReadiness? readiness,
    BandAlertsRuntime? runtime,
    bool? isLoading,
    String? errorMessage,
    String? lastForwardStatus,
    bool clearError = false,
  }) => BandAlertsState(
    config: config ?? this.config,
    readiness: readiness ?? this.readiness,
    runtime: runtime ?? this.runtime,
    isLoading: isLoading ?? this.isLoading,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    lastForwardStatus: lastForwardStatus ?? this.lastForwardStatus,
  );
}

/// Per-app vibration patterns for band alerts. Loads on the first [start],
/// [patternFor] or [setPattern], never on construction.
class BandAlertsAppPatterns {
  BandAlertsAppPatterns(this._storage, {this.fallback});

  final BandAlertsAppPatternsStorage _storage;

  /// The buzz for an app with no pattern of its own, read on each use; the
  /// strap's app alert default when null.
  final VibrationPattern? Function()? fallback;
  final Rx<Map<String, VibrationPattern>> patterns =
      Rx<Map<String, VibrationPattern>>(const <String, VibrationPattern>{});
  bool _started = false;

  void _log(String msg) =>
      AppLogger.instance.log(msg, tag: 'band_alerts_patterns');

  void start() {
    if (_started) return;
    _started = true;
    unawaited(_bootstrap());
  }

  Future<void>? _loading;

  /// Starts the load if needed and waits for it; a failure is rethrown and
  /// the next call tries again.
  Future<void> ensureLoaded() {
    start();
    return _loading ??= _bootstrap().whenComplete(() => _loading = null);
  }

  Future<void> _bootstrap() async {
    final loaded = await _storage.load();
    patterns.value = Map<String, VibrationPattern>.unmodifiable(loaded);
  }

  VibrationPattern patternFor(String packageId) {
    start();
    return patterns.value[packageId] ??
        fallback?.call() ??
        VibrationSlot.appAlerts.defaultPattern;
  }

  Future<void> setPattern(String packageId, VibrationPattern pattern) async {
    start();
    final next = {...patterns.value, packageId: pattern};
    await _storage.save(next);
    patterns.value = Map<String, VibrationPattern>.unmodifiable(next);
    _log('pattern saved $packageId (${pattern.onOffMs.length} items)');
  }
}

/// The vibration pattern repeated for an incoming call. Loads on the first
/// [start], [current] or [setPattern], never on construction.
class BandAlertsCallPattern {
  BandAlertsCallPattern(this._storage);

  final BandAlertsCallPatternStorage _storage;
  final Rx<VibrationPattern> pattern = Rx<VibrationPattern>(
    VibrationSlot.incomingCall.defaultPattern,
  );
  bool _started = false;

  void _log(String msg) =>
      AppLogger.instance.log(msg, tag: 'band_alerts_call_pattern');

  void start() {
    if (_started) return;
    _started = true;
    unawaited(_bootstrap());
  }

  Future<void>? _loading;

  /// Starts the load if needed and waits for it; a failure is rethrown and
  /// the next call tries again.
  Future<void> ensureLoaded() {
    start();
    return _loading ??= _bootstrap().whenComplete(() => _loading = null);
  }

  Future<void> _bootstrap() async {
    pattern.value = await _storage.load();
  }

  VibrationPattern get current {
    start();
    return pattern.value;
  }

  Future<void> setPattern(VibrationPattern value) async {
    start();
    await _storage.save(value);
    pattern.value = value;
    _log('call pattern saved (${value.onOffMs.length} items)');
  }
}

/// What one activation attempt achieved.
typedef _Activation = ({BandAlertsRuntime runtime, String? message});

/// Band alert forwarding: holds the band lease while alerts are on, runs every
/// strap-touching or config operation one at a time, and ignores a link-loss
/// callback from a lease that is no longer held. Nothing runs until [start].
///
/// The saved [BandAlertsConfig.enabled] is the user's intent: only an explicit
/// [setEnabled] changes it. Every failure stops forwarding and leaves the
/// intent alone. A strap that is lost, out of range or busy is waited for
/// through [BandSessionService.waitForStrap] with the foreground service left
/// running. A sync takes the strap through [yieldFor].
class BandAlertsService extends GetxService implements StrapYielder {
  BandAlertsService({
    required BandSessionService band,
    required BandAlertsPrefsStorage prefs,
    required this.appPatterns,
    required this.callPattern,
    required this.phoneOptions,
    BandAlertsPermissions? permissions,
    BandAlertsInitService? strapInit,
  }) : _band = band,
       _prefs = prefs,
       _permissions = permissions ?? BandAlertsPermissions(),
       _strapInit = strapInit ?? BandAlertsInitService(log: _log);

  final BandSessionService _band;
  final BandAlertsPrefsStorage _prefs;
  final BandAlertsPermissions _permissions;
  final BandAlertsInitService _strapInit;
  final BandAlertsAppPatterns appPatterns;
  final BandAlertsCallPattern callPattern;
  final PhoneAlertOptionsService phoneOptions;

  final Rx<BandAlertsState> alerts = Rx<BandAlertsState>(
    const BandAlertsState(),
  );
  BandAlertsState get _state => alerts.value;
  set _state(BandAlertsState next) => alerts.value = next;

  bool _started = false;
  BandLease? _lease;
  BandAlertsForwarder? _forwarder;
  bool _foregroundStarted = false;

  /// Keeps the service's notification on the real link state, whatever
  /// changed it.
  StreamSubscription<BandSessionSnapshot>? _linkWatch;
  bool? _shownConnected;

  /// Identifies the open strap wait; null while none is open. A wait that
  /// ends after it was replaced or stopped changes nothing.
  Object? _strapWait;

  /// Tail of the strap-touching operations, which run one at a time so a
  /// superseded setup can never act after a newer one.
  Future<void> _tail = Future.value();

  Future<T> _serial<T>(Future<T> Function() op) {
    final result = _tail.then((_) => op());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  static void _log(String msg) =>
      AppLogger.instance.log(msg, tag: 'band_alerts');

  /// Re-arms alerts left on. Idempotent.
  void start() {
    if (_started) return;
    _started = true;
    _serial(_bootstrap);
  }

  @override
  void onClose() {
    unawaited(_stopRuntime());
    super.onClose();
  }

  Future<void> _bootstrap() async {
    final config = await _prefs.load();
    final readiness = await _permissions.check(config);
    _state = BandAlertsState(
      config: config,
      readiness: readiness,
      runtime: config.enabled
          ? BandAlertsRuntime.waitingForStrap
          : BandAlertsRuntime.off,
    );

    await _reconcile(config, readiness);
    _state = _state.copyWith(isLoading: false);
  }

  Future<void> refreshReadiness() async {
    final readiness = await _permissions.check(_state.config);
    _state = _state.copyWith(readiness: readiness, clearError: true);
  }

  Future<void> requestPermissions() => _serial(() async {
    await _permissions.requestFor(_state.config);
    await refreshReadiness();
    await _reconcile(_state.config, _state.readiness);
  });

  /// Saves the user's choice, then tries to act on it. A failed attempt keeps
  /// the choice and shows [BandAlertsRuntime.waitingForStrap],
  /// [BandAlertsRuntime.busy] or [BandAlertsRuntime.actionNeeded].
  Future<bool> setEnabled(bool enabled) => _serial(() async {
    if (enabled) _band.endOwnerHold();
    if (!enabled) {
      final next = _state.config.copyWith(enabled: false);
      await _prefs.save(next);
      _state = _state.copyWith(config: next);
      await _stopRuntime(endCall: true);
      _setRuntime(BandAlertsRuntime.off);
      _log('band alerts off');
      return true;
    }

    final next = _state.config.copyWith(enabled: true);
    await _prefs.save(next);
    _state = _state.copyWith(config: next, clearError: true);
    final readiness = await _permissions.check(next);
    _state = _state.copyWith(readiness: readiness);
    await _reconcile(next, readiness);
    return _state.isForwarding;
  });

  /// One manual attempt to forward again after a failure.
  Future<void> retry() => _serial(() async {
    if (!_state.config.enabled) return;
    _band.endOwnerHold();
    await refreshReadiness();
    await _reconcile(_state.config, _state.readiness);
  });

  /// Called when the app returns to the foreground. Rechecks permissions, then
  /// makes at most one activation attempt for this event.
  Future<void> onAppResumed() => _serial(_resume);

  /// Android reports the strap near. An attempt already on, or the link it
  /// made, is left to finish.
  Future<void> onStrapNear() {
    start();
    // Asked in turn: the start above may be the one that begins the attempt.
    return _serial(() async {
      if (!_band.isReachingStrap) await _resume();
    });
  }

  Future<void> _resume() async {
    // Read while off too: the page shows what was granted in settings.
    await refreshReadiness();
    final config = _state.config;
    if (!config.enabled) return;
    if (!_permissionsAllow(config, _state.readiness)) {
      await _stopRuntime(endCall: true);
      _setRuntime(BandAlertsRuntime.actionNeeded);
      return;
    }
    if (_state.isForwarding && _lease != null) return;
    await _reconcile(config, _state.readiness);
  }

  /// A sync may take the strap unless a call is ringing.
  @override
  bool get canYieldNow => !(_forwarder?.inCall ?? false);

  /// Pauses forwarding for [op]: the forwarder stops and the lease is
  /// released, the foreground service keeps running, and alerts re-arm when
  /// [op] ends, even when it throws. Runs [op] alone when alerts hold no
  /// lease. The saved choice is unchanged. Alerts left on that have not
  /// started yet (a cold start) start after [op], on the link it opened.
  @override
  Future<T> yieldFor<T>(Future<T> Function() op) {
    final result = _serial(() => _paused(op));
    start();
    return result;
  }

  Future<T> _paused<T>(Future<T> Function() op) async {
    // Live HR refuses [op], so there is nothing to pause for.
    if (_lease == null || _band.snapshot.value.liveHr) return op();
    _log('band alerts paused');
    await _releaseStrap(endCall: true);
    _setRuntime(BandAlertsRuntime.busy);
    try {
      return await op();
    } finally {
      await _reconcile(_state.config, _state.readiness);
      _log('band alerts resumed: ${_state.runtime.name}');
    }
  }

  Future<void> setForwardCalls(bool value) =>
      _updateConfig((c) => c.copyWith(forwardCalls: value));

  Future<void> setCallsOnly(bool value) =>
      _updateConfig((c) => c.copyWith(callsOnly: value));

  Future<void> togglePackage(String packageId, bool selected) =>
      _updateConfig((c) {
        final pkgs = Set<String>.from(c.allowedPackages);
        if (selected) {
          pkgs.add(packageId);
        } else {
          pkgs.remove(packageId);
        }
        return c.copyWith(allowedPackages: pkgs);
      });

  /// [change] sees the config left by any earlier queued update.
  Future<void> _updateConfig(
    BandAlertsConfig Function(BandAlertsConfig) change,
  ) => _serial(() async {
    final next = change(_state.config);
    await _prefs.save(next);
    final readiness = await _permissions.check(next);
    _state = _state.copyWith(config: next, readiness: readiness);
    await _reconcile(next, readiness);
  });

  bool _permissionsAllow(
    BandAlertsConfig config,
    BandAlertsReadiness readiness,
  ) => config.hasForwardingTarget && readiness.hasPermissionsFor(config);

  Future<void> _reconcile(
    BandAlertsConfig config,
    BandAlertsReadiness readiness,
  ) async {
    if (!config.enabled) {
      await _stopRuntime();
      _setRuntime(BandAlertsRuntime.off);
      return;
    }
    if (!_permissionsAllow(config, readiness)) {
      await _stopRuntime(endCall: true);
      _setRuntime(BandAlertsRuntime.actionNeeded);
      return;
    }
    final result = await _activate(config);
    _setRuntime(result.runtime, error: result.message);
  }

  /// Holds the band lease for as long as alerts are on. Calling it again while
  /// active re-runs strap setup for the changed [config] on the same lease and
  /// keeps the running forwarder, so a ringing call keeps buzzing.
  ///
  /// The foreground service starts first: Android refuses it once the app is
  /// in the background, and a strap out of range takes a minute to report.
  Future<_Activation> _activate(BandAlertsConfig config) async {
    final blocked = await _startForeground();
    if (blocked != null) return blocked;

    if (_lease == null) {
      try {
        final lease = await _openLease();
        _lease = lease;
        lease.onLost(() => _onLinkLost(lease));
        await _stopWaiting();
      } on BandUnavailable catch (e) {
        return _waitForStrap((
          runtime: e.failure == null
              ? BandAlertsRuntime.busy
              : BandAlertsRuntime.waitingForStrap,
          message: e.message,
        ));
      }
    }

    final link = _lease!.link;
    final NotificationCaps caps;
    try {
      caps = await _band.inTurn(
        () => _strapInit.run(link, forwardCalls: config.forwardCalls),
      );
    } catch (e) {
      _log('✗ band alerts init failed: $e');
      if (link.wentSilent) {
        await _releaseStrap(endCall: true);
        return _waitForStrap(_strapLost);
      }
      await _stopRuntime(endCall: true);
      return (
        runtime: BandAlertsRuntime.actionNeeded,
        message: 'Strap setup failed — close Zepp if open, then retry',
      );
    }

    if (_forwarder case final forwarder?) {
      forwarder.caps = caps;
    } else {
      _forwarder = BandAlertsForwarder(
        link: link,
        caps: caps,
        readConfig: () => _state.config,
        setStatus: _setForwardStatus,
        appPattern: (pkg) => appPatterns.patternFor(pkg),
        callPattern: () => callPattern.current,
        readOptions: () => phoneOptions.current,
      )..start();
    }
    final apps = config.allowedPackages.length;
    _setForwardStatus(
      apps == 0
          ? 'Ready — add apps to allowlist for message alerts'
          : 'Ready — listening ($apps app${apps == 1 ? '' : 's'})',
    );
    _log('band alerts active');
    return (runtime: BandAlertsRuntime.forwarding, message: null);
  }

  /// Starts the foreground service; the result is null, or what to show when
  /// Android refused it.
  Future<_Activation?> _startForeground() async {
    try {
      await BandAlertsPlatform.startForeground();
      _foregroundStarted = true;
      _linkWatch ??= _band.snapshot.listen(
        (link) => unawaited(_showStrap(link.isConnected)),
      );
      await _showStrap(_band.snapshot.value.isConnected);
      return null;
    } catch (e) {
      _log('✗ notification service start failed: $e');
      await _stopRuntime(endCall: true);
      return (
        runtime: BandAlertsRuntime.actionNeeded,
        message:
            'Android blocked the band alerts service. Keep the app open, then retry.',
      );
    }
  }

  _Activation get _strapLost => (
    runtime: BandAlertsRuntime.waitingForStrap,
    message: _band.canWaitForStrap
        ? 'Strap disconnected. Alerts resume when it is in range.'
        : 'Strap disconnected. Retry when it is in range.',
  );

  /// Leaves the strap to the band service's wait, with the foreground service
  /// still running, and returns [waiting] to show meanwhile. Stops everything
  /// when the band service would not wait: no strap, a rejected key or an
  /// owner's disconnect.
  Future<_Activation> _waitForStrap(_Activation waiting) async {
    if (!_band.canWaitForStrap) {
      await _stopRuntime();
      return waiting;
    }
    if (_strapWait == null) {
      final wait = _strapWait = Object();
      unawaited(
        _band.waitForStrap(_log).then((back) => _onWaitEnded(wait, back)),
      );
    }
    return waiting;
  }

  Future<void> _onWaitEnded(Object wait, bool back) => _serial(() async {
    if (!identical(_strapWait, wait)) return;
    _strapWait = null;
    if (!back) {
      await _stopRuntime();
      _setRuntime(
        BandAlertsRuntime.waitingForStrap,
        error: _band.snapshot.value.errorMessage,
      );
      return;
    }
    await refreshReadiness();
    await _reconcile(_state.config, _state.readiness);
    _log('band alerts after strap wait: ${_state.runtime.name}');
  });

  Future<void> _stopWaiting() async {
    if (_strapWait == null) return;
    _strapWait = null;
    await _band.stopWaitingForStrap();
  }

  /// Opens the alerts lease, waiting out the short strap reads that hold the
  /// link for a moment (health settings after a sync, the minute wear query).
  Future<BandLease> _openLease() async {
    for (var attempt = 1; ; attempt++) {
      try {
        return await _band.open(BandSessionOp.bandAlerts);
      } on BandUnavailable catch (e) {
        final holder = e.heldBy;
        final brief =
            holder == BandSessionOp.strapConfig ||
            holder == BandSessionOp.alarms ||
            holder == BandSessionOp.wearCheck;
        if (e.failure != null || !brief || attempt == 3) rethrow;
        await _band.waitWhileHeldBy(holder!);
      }
    }
  }

  void _setRuntime(BandAlertsRuntime runtime, {String? error}) {
    _state = _state.copyWith(
      runtime: runtime,
      errorMessage: error,
      clearError: error == null,
    );
  }

  void _setForwardStatus(String msg) {
    _state = _state.copyWith(lastForwardStatus: msg);
  }

  /// Stops everything runtime-side and leaves the saved choice alone. The
  /// forwarder stops (and its writes finish) before the lease is released.
  Future<void> _stopRuntime({bool endCall = false}) async {
    await _stopWaiting();
    await _releaseStrap(endCall: endCall);
    if (_foregroundStarted) {
      _foregroundStarted = false;
      await _linkWatch?.cancel();
      _linkWatch = null;
      _shownConnected = null;
      await BandAlertsPlatform.stopForeground();
    }
  }

  Future<void> _showStrap(bool connected) async {
    if (_shownConnected == connected) return;
    _shownConnected = connected;
    await BandAlertsPlatform.setStrapConnected(connected);
  }

  /// Stops the forwarder (its writes finish first), then releases the lease.
  Future<void> _releaseStrap({required bool endCall}) async {
    final forwarder = _forwarder;
    _forwarder = null;
    if (forwarder != null) await forwarder.stop(endCall: endCall);
    _lease?.release();
    _lease = null;
  }

  Future<void> _onLinkLost(BandLease lease) => _serial(() async {
    if (!identical(_lease, lease)) return;
    await _releaseStrap(endCall: false);
    final result = await _waitForStrap(_strapLost);
    _setRuntime(result.runtime, error: result.message);
    _log('band alerts lost the strap: ${result.runtime.name}');
  });
}
