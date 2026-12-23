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

/// The one runtime-to-link rule shared by every screen that reports Band
/// alerts: a forwarding run is [BandAlertsRunState.forwarding] even while the
/// link is opening, a blocked run is [BandAlertsRunState.actionNeeded], a busy
/// run is [BandAlertsRunState.paused], and a run that is waiting or off is
/// [BandAlertsRunState.connecting] while the link opens, else
/// [BandAlertsRunState.disconnected].
BandAlertsRunState bandAlertsRunState({
  required BandAlertsRuntime runtime,
  required bool linkOpening,
}) => switch (runtime) {
  BandAlertsRuntime.forwarding => BandAlertsRunState.forwarding,
  BandAlertsRuntime.actionNeeded => BandAlertsRunState.actionNeeded,
  BandAlertsRuntime.busy => BandAlertsRunState.paused,
  BandAlertsRuntime.waitingForStrap ||
  BandAlertsRuntime.off =>
    linkOpening ? BandAlertsRunState.connecting : BandAlertsRunState.disconnected,
};
