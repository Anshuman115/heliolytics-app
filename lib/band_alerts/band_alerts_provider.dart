import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/band_alerts/notification_caps.dart';
import 'package:heliolytics/band_alerts/band_alerts_config.dart';
import 'package:heliolytics/band_alerts/band_alerts_readiness.dart';
import 'package:heliolytics/strap/link/band_session_state.dart';
import 'package:heliolytics/band_alerts/band_alerts_forwarder.dart';
import 'package:heliolytics/strap/link/band_session_provider.dart';
import 'package:heliolytics/band_alerts/band_alerts_permissions.dart';
import 'package:heliolytics/band_alerts/band_alerts_platform.dart';
import 'package:heliolytics/band_alerts/band_alerts_init.dart';
import 'package:heliolytics/band_alerts/band_alerts_prefs_storage.dart';
import 'package:heliolytics/core/logging/app_logger.dart';

class BandAlertsState {
  final BandAlertsConfig config;
  final BandAlertsReadiness readiness;
  final bool isLoading;
  final String? errorMessage;
  final NotificationCaps notificationCaps;
  final String? lastForwardStatus;

  const BandAlertsState({
    this.config = const BandAlertsConfig(),
    this.readiness = const BandAlertsReadiness(),
    this.isLoading = true,
    this.errorMessage,
    this.notificationCaps = NotificationCaps.v4,
    this.lastForwardStatus,
  });

  bool get isReady => readiness.isReadyFor(config);

  BandAlertsState copyWith({
    BandAlertsConfig? config,
    BandAlertsReadiness? readiness,
    bool? isLoading,
    String? errorMessage,
    NotificationCaps? notificationCaps,
    String? lastForwardStatus,
    bool clearError = false,
  }) =>
      BandAlertsState(
        config: config ?? this.config,
        readiness: readiness ?? this.readiness,
        isLoading: isLoading ?? this.isLoading,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
        notificationCaps: notificationCaps ?? this.notificationCaps,
        lastForwardStatus: lastForwardStatus ?? this.lastForwardStatus,
      );
}

class BandAlertsNotifier extends Notifier<BandAlertsState> {
  final _permissions = BandAlertsPermissions();
  BandLease? _lease;

  void _log(String msg) =>
      AppLogger.instance.log(msg, tag: 'band_alerts');

  void setForwardStatus(String msg) {
    state = state.copyWith(lastForwardStatus: msg);
  }

  @override
  BandAlertsState build() {
    ref.keepAlive();
    _bootstrap();
    return const BandAlertsState();
  }

  Future<void> _bootstrap() async {
    final storage = ref.read(bandAlertsPrefsStorageProvider);
    var config = await storage.load();
    final readiness = await _permissions.check(config);
    state = BandAlertsState(config: config, readiness: readiness);

    if (config.enabled && !readiness.isReadyFor(config)) {
      config = config.copyWith(enabled: false);
      await storage.save(config);
      state = state.copyWith(config: config, isLoading: false);
      return;
    }

    if (config.enabled) {
      final ok = await _activate(config);
      if (!ok) {
        state = state.copyWith(isLoading: false);
        return;
      }
    }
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

  Future<bool> setEnabled(bool enabled) async {
    if (enabled) {
      await refreshReadiness();
      if (!state.isReady) {
        state = state.copyWith(
          errorMessage: 'Complete setup before enabling band alerts',
        );
        return false;
      }
      final ok = await _activate(state.config);
      if (!ok) return false;
      final next = state.config.copyWith(enabled: true);
      await ref.read(bandAlertsPrefsStorageProvider).save(next);
      state = state.copyWith(config: next, clearError: true);
      return true;
    }

    await _deactivate();
    ref.read(bandAlertsForwarderProvider.notifier).stop();
    final next = state.config.copyWith(enabled: false);
    await ref.read(bandAlertsPrefsStorageProvider).save(next);
    state = state.copyWith(config: next, clearError: true);
    return true;
  }

  Future<void> setForwardCalls(bool value) async {
    var next = state.config.copyWith(forwardCalls: value);
    if (!value) next = next.copyWith(callsOnly: false);
    await _persistConfig(next);
  }

  Future<void> setCallsOnly(bool value) async {
    final next = state.config.copyWith(
      callsOnly: value,
      clearAllowlist: value,
    );
    await _persistConfig(next);
  }

  Future<void> togglePackage(String packageId, bool selected) async {
    final pkgs = Set<String>.from(state.config.allowedPackages);
    if (selected) {
      pkgs.add(packageId);
    } else {
      pkgs.remove(packageId);
    }
    final next = state.config.copyWith(
      allowedPackages: pkgs,
      callsOnly: false,
    );
    await _persistConfig(next);
  }

  Future<void> _persistConfig(BandAlertsConfig next) async {
    final wasEnabled = state.config.enabled;
    await ref.read(bandAlertsPrefsStorageProvider).save(next);
    final readiness = await _permissions.check(next);
    state = state.copyWith(config: next, readiness: readiness);

    if (wasEnabled && !readiness.isReadyFor(next)) {
      await setEnabled(false);
    } else if (next.enabled && readiness.isReadyFor(next)) {
      if (!await _activate(next)) await setEnabled(false);
    }
  }

  /// Holds the band lease for as long as alerts are on. Calling it again while
  /// active re-runs strap setup for the changed [config] on the same lease.
  Future<bool> _activate(BandAlertsConfig config) async {
    if (_lease == null) {
      try {
        final lease = await ref
            .read(bandSessionProvider.notifier)
            .open(BandSessionOp.bandAlerts);
        lease.link.addDisconnectListener(_onLinkLost);
        _lease = lease;
      } on BandUnavailable catch (e) {
        state = state.copyWith(errorMessage: e.message);
        return false;
      }
    }

    final link = _lease!.link;
    final forwarder = ref.read(bandAlertsForwarderProvider.notifier);
    forwarder.start(link);

    final init = await BandAlertsInitService(
      log: _log,
    ).run(link, forwardCalls: config.forwardCalls);
    if (!init.success) {
      forwarder.stop();
      _releaseLease();
      state = state.copyWith(
        errorMessage: 'Strap setup failed — close Zepp if open, then retry',
      );
      return false;
    }

    state = state.copyWith(notificationCaps: init.notificationCaps);
    await BandAlertsPlatform.startForeground();
    final apps = config.allowedPackages.length;
    setForwardStatus(
      apps == 0
          ? 'Ready — add apps to allowlist for message alerts'
          : 'Ready — listening ($apps app${apps == 1 ? '' : 's'})',
    );
    _log('band alerts active — sync and live HR blocked');
    return true;
  }

  Future<void> _deactivate() async {
    await BandAlertsPlatform.stopForeground();
    _releaseLease();
    _log('band alerts off');
  }

  void _releaseLease() {
    final lease = _lease;
    if (lease == null) return;
    _lease = null;
    lease.link.removeDisconnectListener(_onLinkLost);
    lease.release();
  }

  void _onLinkLost() => unawaited(_handleLinkLost());

  Future<void> _handleLinkLost() async {
    if (_lease == null) return;
    ref.read(bandAlertsForwarderProvider.notifier).stop();
    await BandAlertsPlatform.stopForeground();
    _releaseLease();
    final next = state.config.copyWith(enabled: false);
    await ref.read(bandAlertsPrefsStorageProvider).save(next);
    state = state.copyWith(
      config: next,
      errorMessage:
          'Strap disconnected. Toggle band alerts off and on to recover.',
    );
    _log('link lost — band alerts disabled');
  }
}

final bandAlertsProvider =
    NotifierProvider<BandAlertsNotifier, BandAlertsState>(
  BandAlertsNotifier.new,
);
