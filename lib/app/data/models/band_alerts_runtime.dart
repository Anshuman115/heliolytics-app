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
