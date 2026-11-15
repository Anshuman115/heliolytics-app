import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/strap/health_config/health_config_port.dart';
import 'package:heliolytics/strap/health_config/health_config_service.dart';
import 'package:heliolytics/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/strap/health_config/strap_health_preferences_storage.dart';
import 'package:heliolytics/strap/link/band_link.dart';
import 'package:heliolytics/strap/link/band_session_provider.dart';
import 'package:heliolytics/strap/link/band_session_state.dart';

class StrapHealthConfigNotifier extends Notifier<StrapHealthConfigState> {
  @override
  StrapHealthConfigState build() {
    // What the strap reported is stale once the link drops.
    ref.listen(bandSessionProvider.select((band) => band.linkState), (
      previous,
      next,
    ) {
      if (previous != BandLinkState.connected) return;
      if (next == BandLinkState.disconnected) _invalidateActualState();
      if (next == BandLinkState.error) {
        _invalidateActualState(disconnected: true);
      }
    });
    return const StrapHealthConfigState();
  }

  void _invalidateActualState({bool disconnected = false}) {
    state = StrapHealthConfigState(
      phase: disconnected
          ? StrapHealthConfigPhase.error
          : StrapHealthConfigPhase.idle,
      desired: state.desired,
      error: disconnected ? 'Strap disconnected.' : null,
    );
  }

  Future<void> load() async {
    if (state.isBusy) return;
    await _withBand((link) async {
      await reconcileWithinSession(link);
    });
  }

  Future<void> setAllDay(bool on) async {
    if (state.isBusy) return;
    await _withBand(
      (link) => _applyUserChange(
        link,
        (service, port, config) => config.spo2AllDay == on
            ? Future.value(config)
            : service.setAllDay(port, on, version: config.version),
      ),
      saveChoice: () async {
        await ref.read(strapHealthPreferencesStorageProvider).saveAllDay(on);
        state = state.copyWith(
          desired: StrapHealthDesiredState(
            allDay: on,
            lowAlert: state.desired.lowAlert,
          ),
        );
      },
    );
  }

  Future<void> setLowAlert(int value) async {
    requireStrapHealthLowAlertChoice(value);
    if (state.isBusy) return;
    await _withBand(
      (link) => _applyUserChange(
        link,
        (service, port, config) => config.spo2LowAlert == value
            ? Future.value(config)
            : service.setLowAlert(port, value, version: config.version),
      ),
      saveChoice: () async {
        await ref
            .read(strapHealthPreferencesStorageProvider)
            .saveLowAlert(value);
        state = state.copyWith(
          desired: StrapHealthDesiredState(
            allDay: state.desired.allDay,
            lowAlert: value,
          ),
        );
      },
    );
  }

  /// Runs while the caller holds a band lease on [link] (sync or strap config).
  Future<HealthConfigSnapshot> reconcileWithinSession(BandLink link) async {
    state = state.copyWith(
      phase: StrapHealthConfigPhase.loading,
      clearError: true,
    );
    try {
      _validateLink(link);
      final port = BandLinkHealthConfigPort(link);
      final service = HealthConfigService(log: _log);
      var config = await service.read(port);
      _validateLink(link);
      final desired = await ref
          .read(strapHealthPreferencesStorageProvider)
          .load();
      _validateLink(link);
      state = state.copyWith(desired: desired);
      if (desired.allDay != null && desired.allDay != config.spo2AllDay) {
        state = state.copyWith(
          phase: StrapHealthConfigPhase.applying,
          config: config,
        );
        config = await service.setAllDay(
          port,
          desired.allDay!,
          version: config.version,
        );
        _validateLink(link);
      }
      if (desired.lowAlert != null && desired.lowAlert != config.spo2LowAlert) {
        state = state.copyWith(
          phase: StrapHealthConfigPhase.applying,
          config: config,
        );
        config = await service.setLowAlert(
          port,
          desired.lowAlert!,
          version: config.version,
        );
        _validateLink(link);
      }
      state = state.copyWith(
        phase: StrapHealthConfigPhase.ready,
        config: config,
        clearError: true,
      );
      return config;
    } on HealthConfigError catch (error) {
      _showError(error);
      rethrow;
    }
  }

  /// The link can only die while leased, never be replaced.
  void _validateLink(BandLink link) {
    if (link.isCommsReady) return;
    throw const HealthConfigError(
      HealthConfigErrorKind.disconnected,
      'Strap disconnected. Reconnect before reading health settings.',
      requiresReconnect: true,
    );
  }

  Future<void> _applyUserChange(
    BandLink link,
    Future<HealthConfigSnapshot> Function(
      HealthConfigService service,
      HealthConfigPort port,
      HealthConfigSnapshot config,
    )
    apply,
  ) async {
    final port = BandLinkHealthConfigPort(link);
    final service = HealthConfigService(log: _log);
    final config = await service.read(port);
    _validateLink(link);
    final next = await apply(service, port, config);
    _validateLink(link);
    state = state.copyWith(
      phase: StrapHealthConfigPhase.ready,
      config: next,
      clearError: true,
    );
  }

  /// Leases the strap for [operation]. [saveChoice] runs once the strap is
  /// reachable, so a blocked or failed connect saves nothing.
  Future<void> _withBand(
    Future<void> Function(BandLink) operation, {
    Future<void> Function()? saveChoice,
  }) async {
    state = state.copyWith(
      phase: saveChoice == null
          ? StrapHealthConfigPhase.loading
          : StrapHealthConfigPhase.applying,
      clearError: true,
    );
    final BandLease lease;
    try {
      lease = await ref
          .read(bandSessionProvider.notifier)
          .open(BandSessionOp.strapConfig);
    } on BandUnavailable catch (e) {
      state = state.copyWith(
        phase: StrapHealthConfigPhase.error,
        error: e.message,
      );
      return;
    }
    try {
      if (saveChoice != null) {
        try {
          await saveChoice();
        } catch (e) {
          _log('could not save the health choice: $e');
          state = state.copyWith(
            phase: StrapHealthConfigPhase.error,
            error: 'Could not save the health setting.',
          );
          return;
        }
      }
      await operation(lease.link);
    } on HealthConfigError catch (error) {
      _showError(error);
    } finally {
      lease.release();
    }
  }

  void _showError(HealthConfigError error) {
    state = state.copyWith(
      phase: StrapHealthConfigPhase.error,
      config: error.requiresReconnect ? null : error.actual,
      error: error.message,
      clearConfig: error.requiresReconnect || error.actual == null,
    );
  }

  void _log(String message) =>
      AppLogger.instance.log(message, tag: 'strap_health_config');
}

final strapHealthConfigProvider =
    NotifierProvider<StrapHealthConfigNotifier, StrapHealthConfigState>(
      StrapHealthConfigNotifier.new,
    );
