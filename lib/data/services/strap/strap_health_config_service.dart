import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/health_config/health_config_port.dart';
import 'package:heliolytics/data/services/strap/health_config/health_config_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_preferences_storage.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

/// Reads, applies and verifies the strap's SpO2 health settings. Kept as a
/// service so it outlives the screens that use it.
class StrapHealthConfigService extends GetxService {
  StrapHealthConfigService({
    required BandSessionService band,
    required StrapHealthPreferencesStorage preferences,
    void Function(String)? log,
  }) : _band = band,
       _prefs = preferences,
       _log = log ?? _defaultLog,
       _lastLinkState = band.snapshot.value.linkState {
    _linkSub = _band.snapshot.listen(_onSnapshot);
  }

  final BandSessionService _band;
  final StrapHealthPreferencesStorage _prefs;
  final void Function(String) _log;
  final Rx<StrapHealthConfigState> state = Rx(const StrapHealthConfigState());

  StreamSubscription<BandSessionSnapshot>? _linkSub;
  late BandLinkState _lastLinkState;

  /// Set when another strap operation refused a read; the read runs again
  /// once the strap is connected and free.
  bool _retryWhenFree = false;

  void _onSnapshot(BandSessionSnapshot next) {
    final previous = _lastLinkState;
    _lastLinkState = next.linkState;
    if (previous != next.linkState) _onLinkState(previous, next.linkState);
    if (_retryWhenFree && next.isConnected && _isFree(next.activeOp)) {
      _retryWhenFree = false;
      // After the releasing operation returns, so it never finds the lock
      // taken again inside its own release. A sync that held the strap reads
      // the settings itself.
      scheduleMicrotask(() {
        if (state.value.config == null) unawaited(load());
      });
    }
  }

  static bool _isFree(BandSessionOp holder) =>
      holder == BandSessionOp.none ||
      BandSessionOp.strapConfig.canShareLinkHeldBy(holder);

  /// What the strap reported is stale once the link drops.
  void _onLinkState(BandLinkState previous, BandLinkState next) {
    if (previous != BandLinkState.connected) return;
    final lost = next == BandLinkState.error;
    if (!lost && next != BandLinkState.disconnected) return;
    state.value = StrapHealthConfigState(
      phase: lost ? StrapHealthConfigPhase.error : StrapHealthConfigPhase.idle,
      desired: state.value.desired,
      error: lost ? 'Strap disconnected.' : null,
    );
  }

  Future<void> load() async {
    if (state.value.isBusy) return;
    await _withBand(StrapHealthConfigPhase.loading, reconcileWithinSession);
  }

  Future<void> setAllDay(bool on) async {
    if (state.value.isBusy) return;
    await _withBand(
      StrapHealthConfigPhase.applying,
      (link) => _applyUserChange(link, StrapHealthDesiredState(allDay: on)),
      saveChoice: () async {
        await _prefs.saveAllDay(on);
        state.value = state.value.copyWith(
          desired: StrapHealthDesiredState(
            allDay: on,
            lowAlert: state.value.desired.lowAlert,
          ),
        );
      },
    );
  }

  Future<void> setLowAlert(int value) async {
    requireStrapHealthLowAlertChoice(value);
    if (state.value.isBusy) return;
    await _withBand(
      StrapHealthConfigPhase.applying,
      (link) =>
          _applyUserChange(link, StrapHealthDesiredState(lowAlert: value)),
      saveChoice: () async {
        await _prefs.saveLowAlert(value);
        state.value = state.value.copyWith(
          desired: StrapHealthDesiredState(
            allDay: state.value.desired.allDay,
            lowAlert: value,
          ),
        );
      },
    );
  }

  /// Runs while the caller holds a band lease on [link] (sync or strap config).
  Future<HealthConfigSnapshot> reconcileWithinSession(BandLink link) async {
    state.value = state.value.copyWith(
      phase: StrapHealthConfigPhase.loading,
      clearError: true,
    );
    try {
      _validateLink(link);
      final port = BandLinkHealthConfigPort(link);
      final service = HealthConfigService(log: _log);
      final config = await service.read(port);
      _validateLink(link);
      final desired = await _prefs.load();
      _validateLink(link);
      state.value = state.value.copyWith(desired: desired);
      final applied = await _applyChoices(link, service, port, config, desired);
      state.value = state.value.copyWith(
        phase: StrapHealthConfigPhase.ready,
        config: applied,
        clearError: true,
      );
      return applied;
    } on HealthConfigError catch (error) {
      _showError(error);
      rethrow;
    } catch (error) {
      _showUnexpected(error);
      rethrow;
    }
  }

  /// The link can only die while leased, never be replaced.
  void _validateLink(BandLink link) {
    if (link.isCommsReady) return;
    throw const HealthConfigError(
      'Strap disconnected. Reconnect before reading health settings.',
      requiresReconnect: true,
    );
  }

  Future<HealthConfigSnapshot> _applyChoices(
    BandLink link,
    HealthConfigService service,
    HealthConfigPort port,
    HealthConfigSnapshot config,
    StrapHealthDesiredState choices,
  ) async {
    var current = config;
    final allDay = choices.allDay;
    if (allDay != null && allDay != current.spo2AllDay) {
      state.value = state.value.copyWith(
        phase: StrapHealthConfigPhase.applying,
        config: current,
      );
      current = await service.setAllDay(port, allDay, version: current.version);
      _validateLink(link);
    }
    final lowAlert = choices.lowAlert;
    if (lowAlert != null && lowAlert != current.spo2LowAlert) {
      state.value = state.value.copyWith(
        phase: StrapHealthConfigPhase.applying,
        config: current,
      );
      current = await service.setLowAlert(
        port,
        lowAlert,
        version: current.version,
      );
      _validateLink(link);
    }
    return current;
  }

  Future<void> _applyUserChange(
    BandLink link,
    StrapHealthDesiredState choices,
  ) async {
    final port = BandLinkHealthConfigPort(link);
    final service = HealthConfigService(log: _log);
    final config = await service.read(port);
    _validateLink(link);
    final next = await _applyChoices(link, service, port, config, choices);
    state.value = state.value.copyWith(
      phase: StrapHealthConfigPhase.ready,
      config: next,
      clearError: true,
    );
  }

  /// Leases the strap for the operation in [phase]. [saveChoice] runs once the
  /// strap is reachable, so a blocked or failed connect saves nothing.
  Future<void> _withBand(
    StrapHealthConfigPhase phase,
    Future<void> Function(BandLink) operation, {
    Future<void> Function()? saveChoice,
  }) async {
    state.value = state.value.copyWith(phase: phase, clearError: true);
    try {
      await _band.withLink(BandSessionOp.strapConfig, (link) async {
        if (saveChoice != null) {
          try {
            await saveChoice();
          } catch (e) {
            _log('could not save the health choice: $e');
            state.value = state.value.copyWith(
              phase: StrapHealthConfigPhase.error,
              error: 'Could not save the health setting.',
            );
            return;
          }
        }
        await operation(link);
      });
    } on BandUnavailable catch (e) {
      // No failure means another operation holds the strap. That is not a
      // read failure: a refused read waits, and a refused choice shows why.
      final busy = e.failure == null;
      if (busy) _retryWhenFree = true;
      state.value = busy && saveChoice == null
          ? state.value.copyWith(
              phase: state.value.config == null
                  ? StrapHealthConfigPhase.idle
                  : StrapHealthConfigPhase.ready,
              clearError: true,
            )
          : state.value.copyWith(
              phase: StrapHealthConfigPhase.error,
              error: e.message,
            );
    } on HealthConfigError catch (error) {
      _showError(error);
    } catch (error) {
      _showUnexpected(error);
    }
  }

  /// Any other failure still ends the read: a phase left at loading would
  /// draw the settings card as a skeleton for good.
  void _showUnexpected(Object error) {
    _log('health settings failed: $error');
    state.value = state.value.copyWith(
      phase: StrapHealthConfigPhase.error,
      error: 'Could not read the strap settings.',
      clearConfig: true,
    );
  }

  void _showError(HealthConfigError error) {
    state.value = state.value.copyWith(
      phase: StrapHealthConfigPhase.error,
      config: error.requiresReconnect ? null : error.actual,
      error: error.message,
      clearConfig: error.requiresReconnect || error.actual == null,
    );
  }

  @override
  void onClose() {
    _linkSub?.cancel();
    super.onClose();
  }

  static void _defaultLog(String message) =>
      AppLogger.instance.log(message, tag: 'strap_health_config');
}
