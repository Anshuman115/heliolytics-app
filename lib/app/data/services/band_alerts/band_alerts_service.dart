import 'dart:async';

import 'package:get/get.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_app_patterns_storage.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_call_pattern_storage.dart';
import 'package:heliolytics/app/data/models/band_alerts_config.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_forwarder.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_init.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_permissions.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_platform.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_prefs_storage.dart';
import 'package:heliolytics/app/data/models/band_alerts_readiness.dart';
import 'package:heliolytics/app/data/models/notification_caps.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';

class BandAlertsState {
  final BandAlertsConfig config;
  final BandAlertsReadiness readiness;
  final bool isLoading;
  final String? errorMessage;
  final String? lastForwardStatus;

  const BandAlertsState({
    this.config = const BandAlertsConfig(),
    this.readiness = const BandAlertsReadiness(),
    this.isLoading = true,
    this.errorMessage,
    this.lastForwardStatus,
  });

  bool get isReady => readiness.isReadyFor(config);

  BandAlertsState copyWith({
    BandAlertsConfig? config,
    BandAlertsReadiness? readiness,
    bool? isLoading,
    String? errorMessage,
    String? lastForwardStatus,
    bool clearError = false,
  }) => BandAlertsState(
    config: config ?? this.config,
    readiness: readiness ?? this.readiness,
    isLoading: isLoading ?? this.isLoading,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    lastForwardStatus: lastForwardStatus ?? this.lastForwardStatus,
  );
}

/// Per-app vibration patterns for band alerts. Loads on the first [start],
/// [patternFor] or [setPattern], never on construction.
class BandAlertsAppPatterns {
  BandAlertsAppPatterns(this._storage);

  final BandAlertsAppPatternsStorage _storage;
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

  Future<void> _bootstrap() async {
    final loaded = await _storage.load();
    patterns.value = Map<String, VibrationPattern>.unmodifiable(loaded);
  }

  VibrationPattern patternFor(String packageId) {
    start();
    return patterns.value[packageId] ?? VibrationSlot.appAlerts.defaultPattern;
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

/// Band alert forwarding: holds the band lease while alerts are on, runs every
/// strap-touching or config operation one at a time, and ignores a link-loss
/// callback from a lease that is no longer held. Nothing runs until [start].
class BandAlertsService extends GetxService {
  BandAlertsService({
    required BandSessionService band,
    required BandAlertsPrefsStorage prefs,
    required this.appPatterns,
    required this.callPattern,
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

  final Rx<BandAlertsState> alerts = Rx<BandAlertsState>(
    const BandAlertsState(),
  );
  BandAlertsState get _state => alerts.value;
  set _state(BandAlertsState next) => alerts.value = next;

  bool _started = false;
  BandLease? _lease;
  BandAlertsForwarder? _forwarder;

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

  /// Re-arms alerts left on. Idempotent; only adapters and controllers call it.
  void start() {
    if (_started) return;
    _started = true;
    _serial(_bootstrap);
  }

  @override
  void onClose() {
    _forwarder?.stop();
    super.onClose();
  }

  Future<void> _bootstrap() async {
    final config = await _prefs.load();
    final readiness = await _permissions.check(config);
    _state = BandAlertsState(config: config, readiness: readiness);

    await _reconcile(config, readiness);
    _state = _state.copyWith(isLoading: false);
  }

  Future<void> refreshReadiness() async {
    final readiness = await _permissions.check(_state.config);
    _state = _state.copyWith(readiness: readiness, clearError: true);
  }

  Future<void> requestPermissions() async {
    await _permissions.requestFor(_state.config);
    await refreshReadiness();
  }

  Future<bool> setEnabled(bool enabled) => _serial(() async {
    if (!enabled) {
      await _disable();
      return true;
    }
    await refreshReadiness();
    if (!_state.isReady) {
      _state = _state.copyWith(
        errorMessage: 'Complete setup before enabling band alerts',
      );
      return false;
    }
    final failure = await _activate(_state.config);
    if (failure != null) {
      await _disable(error: failure);
      return false;
    }
    final next = _state.config.copyWith(enabled: true);
    await _prefs.save(next);
    _state = _state.copyWith(config: next, clearError: true);
    return true;
  });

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

  Future<void> _reconcile(
    BandAlertsConfig config,
    BandAlertsReadiness readiness,
  ) async {
    if (!config.enabled) return;
    if (!readiness.isReadyFor(config)) {
      await _disable();
      return;
    }
    final failure = await _activate(config);
    if (failure != null) await _disable(error: failure);
  }

  /// Holds the band lease for as long as alerts are on. Calling it again while
  /// active re-runs strap setup for the changed [config] on the same lease and
  /// keeps the running forwarder, so a ringing call keeps buzzing.
  /// Returns null on success, else the user-facing failure; a failure leaves
  /// nothing held.
  Future<String?> _activate(BandAlertsConfig config) async {
    if (_lease == null) {
      try {
        final lease = await _band.open(BandSessionOp.bandAlerts);
        _lease = lease;
        lease.onLost(() => _onLinkLost(lease));
      } on BandUnavailable catch (e) {
        return e.message;
      }
    }

    final link = _lease!.link;
    final NotificationCaps caps;
    try {
      caps = await _strapInit.run(link, forwardCalls: config.forwardCalls);
    } catch (e) {
      _log('✗ band alerts init failed: $e');
      await _teardown();
      return 'Strap setup failed — close Zepp if open, then retry';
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
      )..start();
    }
    await BandAlertsPlatform.startForeground();
    final apps = config.allowedPackages.length;
    _setForwardStatus(
      apps == 0
          ? 'Ready — add apps to allowlist for message alerts'
          : 'Ready — listening ($apps app${apps == 1 ? '' : 's'})',
    );
    _log('band alerts active — sync and live HR blocked');
    return null;
  }

  void _setForwardStatus(String msg) {
    _state = _state.copyWith(lastForwardStatus: msg);
  }

  Future<void> _teardown() async {
    _forwarder?.stop();
    _forwarder = null;
    await BandAlertsPlatform.stopForeground();
    _lease?.release();
    _lease = null;
  }

  /// Turns alerts off and persists it. [error] is shown when alerts were
  /// turned off by a failure rather than by the user.
  Future<void> _disable({String? error}) async {
    await _teardown();
    final next = _state.config.copyWith(enabled: false);
    await _prefs.save(next);
    _state = _state.copyWith(
      config: next,
      errorMessage: error,
      clearError: error == null,
    );
    _log('band alerts off${error == null ? '' : ' — $error'}');
  }

  Future<void> _onLinkLost(BandLease lease) => _serial(() async {
    if (!identical(_lease, lease)) return;
    await _disable(
      error: 'Strap disconnected. Toggle band alerts off and on to recover.',
    );
  });
}
