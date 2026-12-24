/// What band alerts are doing right now, separate from the saved
/// [BandAlertsConfig.enabled] choice. A failed run never changes the choice.
enum BandAlertsRuntime {
  /// The user turned alerts off.
  off,

  /// Alerts are on but the strap is not reachable yet.
  waitingForStrap,

  /// Alerts are on but another operation holds the strap.
  busy,

  /// Alerts are on but a permission or setup step is missing.
  actionNeeded,

  /// The foreground service, listener and strap link are ready.
  forwarding,
}

/// Where an enabled Band alerts run stands, from the runtime and the link.
enum BandAlertsRunState {
  forwarding,
  actionNeeded,
  connecting,
  disconnected,

  /// Another strap operation, usually a sync, holds the strap for now.
  paused,
}

/// The one runtime-to-link rule shared by every screen that reports enabled
/// Band alerts. A forwarding, blocked or busy run says so itself. A run that
/// has not reported yet is still being set up, and so is one waiting for the
/// strap while the link opens or, once open, takes its setup: both are
/// [BandAlertsRunState.connecting]. Only a run waiting with no link is
/// [BandAlertsRunState.disconnected].
BandAlertsRunState bandAlertsRunState({
  required BandAlertsRuntime runtime,
  required bool linkUp,
}) => switch (runtime) {
  BandAlertsRuntime.forwarding => BandAlertsRunState.forwarding,
  BandAlertsRuntime.actionNeeded => BandAlertsRunState.actionNeeded,
  BandAlertsRuntime.busy => BandAlertsRunState.paused,
  BandAlertsRuntime.off => BandAlertsRunState.connecting,
  BandAlertsRuntime.waitingForStrap =>
    linkUp ? BandAlertsRunState.connecting : BandAlertsRunState.disconnected,
};
