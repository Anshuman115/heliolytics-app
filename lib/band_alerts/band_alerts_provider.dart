import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/band_alerts/band_alerts_app_patterns_provider.dart';
import 'package:heliolytics/band_alerts/band_alerts_call_pattern_provider.dart';
import 'package:heliolytics/band_alerts/band_alerts_config.dart';
import 'package:heliolytics/band_alerts/band_alerts_forwarder.dart';
import 'package:heliolytics/band_alerts/band_alerts_init.dart';
import 'package:heliolytics/band_alerts/band_alerts_permissions.dart';
import 'package:heliolytics/band_alerts/band_alerts_platform.dart';
import 'package:heliolytics/band_alerts/notification_caps.dart';
import 'package:heliolytics/band_alerts/band_alerts_prefs_storage.dart';
import 'package:heliolytics/band_alerts/band_alerts_readiness.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/services/band_session_service.dart';
import 'package:heliolytics/strap/link/band_session_provider.dart';
import 'package:heliolytics/strap/link/band_session_state.dart';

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
  }) =>
      BandAlertsState(
        config: config ?? this.config,
        readiness: readiness ?? this.readiness,
        isLoading: isLoading ?? this.isLoading,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
        lastForwardStatus: lastForwardStatus ?? this.lastForwardStatus,
      );
}

class BandAlertsNotifier extends Notifier<BandAlertsState> {
  final _permissions = BandAlertsPermissions();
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

  void _log(String msg) =>
      AppLogger.instance.log(msg, tag: 'band_alerts');

  @override
  BandAlertsState build() {
    ref.keepAlive();
    ref.onDispose(() => _forwarder?.stop());
    _serial(_bootstrap);
    return const BandAlertsState();
  }

  Future<void> _bootstrap() async {
    final storage = ref.read(bandAlertsPrefsStorageProvider);
    final config = await storage.load();
    final readiness = await _permissions.check(config);
    state = BandAlertsState(config: config, readiness: readiness);

    await _reconcile(config, readiness);
    state = state.copyWith(isLoading: false);
  }

  Future<void> refreshReadiness() async {
    final readiness = await _permissions.check(state.config);
    state = state.copyWith(readiness: readiness, clearError: true);
  }

  Future<void> requestPermissions() async {
    await _permissions.requestFor(state.config);
    await refreshReadiness();
  }

  Future<bool> setEnabled(bool enabled) => _serial(() async {
    if (!enabled) {
      await _disable();
      return true;
    }
    await refreshReadiness();
    if (!state.isReady) {
      state = state.copyWith(
        errorMessage: 'Complete setup before enabling band alerts',
      );
      return false;
    }
    final failure = await _activate(state.config);
    if (failure != null) {
      await _disable(error: failure);
      return false;
    }
    final next = state.config.copyWith(enabled: true);
    await ref.read(bandAlertsPrefsStorageProvider).save(next);
    state = state.copyWith(config: next, clearError: true);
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
    final next = change(state.config);
    await ref.read(bandAlertsPrefsStorageProvider).save(next);
    final readiness = await _permissions.check(next);
    state = state.copyWith(config: next, readiness: readiness);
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
        final lease = await ref
            .read(bandSessionProvider.notifier)
            .open(BandSessionOp.bandAlerts);
        _lease = lease;
        lease.onLost(() => _onLinkLost(lease));
      } on BandUnavailable catch (e) {
        return e.message;
      }
    }

    final link = _lease!.link;
    final NotificationCaps caps;
    try {
      caps = await BandAlertsInitService(
        log: _log,
      ).run(link, forwardCalls: config.forwardCalls);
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
        readConfig: () => state.config,
        setStatus: _setForwardStatus,
        appPattern: (pkg) =>
            ref.read(bandAlertsAppPatternsProvider.notifier).patternFor(pkg),
        callPattern: () => ref.read(bandAlertsCallPatternProvider),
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
    state = state.copyWith(lastForwardStatus: msg);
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
    final next = state.config.copyWith(enabled: false);
    await ref.read(bandAlertsPrefsStorageProvider).save(next);
    state = state.copyWith(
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

final bandAlertsProvider =
    NotifierProvider<BandAlertsNotifier, BandAlertsState>(
  BandAlertsNotifier.new,
);
