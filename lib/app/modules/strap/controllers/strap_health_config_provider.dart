import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/strap/health_config/health_config_port.dart';
import 'package:heliolytics/app/data/services/strap/health_config/health_config_service.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_preferences_storage.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';

class StrapHealthConfigNotifier extends Notifier<StrapHealthConfigState> {
  @override
  StrapHealthConfigState build() {
    ref.listen(
      bandSessionProvider.select((band) => band.linkState),
      _onLinkState,
    );
    return const StrapHealthConfigState();
  }

  /// What the strap reported is stale once the link drops.
  void _onLinkState(BandLinkState? previous, BandLinkState next) {
    if (previous != BandLinkState.connected) return;
    final lost = next == BandLinkState.error;
    if (!lost && next != BandLinkState.disconnected) return;
    state = StrapHealthConfigState(
      phase: lost ? StrapHealthConfigPhase.error : StrapHealthConfigPhase.idle,
      desired: state.desired,
      error: lost ? 'Strap disconnected.' : null,
    );
  }

  Future<void> load() async {
    if (state.isBusy) return;
    await _withBand(StrapHealthConfigPhase.loading, reconcileWithinSession);
  }

  Future<void> setAllDay(bool on) async {
    if (state.isBusy) return;
    await _withBand(
      StrapHealthConfigPhase.applying,
      (link) => _applyUserChange(link, StrapHealthDesiredState(allDay: on)),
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
      StrapHealthConfigPhase.applying,
      (link) => _applyUserChange(link, StrapHealthDesiredState(lowAlert: value)),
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
      final config = await service.read(port);
      _validateLink(link);
      final desired = await ref
          .read(strapHealthPreferencesStorageProvider)
          .load();
      _validateLink(link);
      state = state.copyWith(desired: desired);
      final applied = await _applyChoices(link, service, port, config, desired);
      state = state.copyWith(
        phase: StrapHealthConfigPhase.ready,
        config: applied,
        clearError: true,
      );
      return applied;
    } on HealthConfigError catch (error) {
      _showError(error);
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
      state = state.copyWith(
        phase: StrapHealthConfigPhase.applying,
        config: current,
      );
      current = await service.setAllDay(port, allDay, version: current.version);
      _validateLink(link);
    }
    final lowAlert = choices.lowAlert;
    if (lowAlert != null && lowAlert != current.spo2LowAlert) {
      state = state.copyWith(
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
    state = state.copyWith(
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
    state = state.copyWith(phase: phase, clearError: true);
    try {
      await ref
          .read(bandSessionProvider.notifier)
          .withLink(BandSessionOp.strapConfig, (link) async {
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
            await operation(link);
          });
    } on BandUnavailable catch (e) {
      state = state.copyWith(phase: StrapHealthConfigPhase.error, error: e.message);
    } on HealthConfigError catch (error) {
      _showError(error);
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
