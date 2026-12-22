/// Charging state reported by the strap battery module on endpoint 0x0029.
enum StrapChargeState { notCharging, charging, full }

/// Version and hardware flags reported by the strap battery module (`02` reply).
class StrapBatteryVersion {
  const StrapBatteryVersion({
    required this.version,
    this.trickleCharge,
    this.solarCharge,
  });

  final int version;
  final bool? trickleCharge;
  final bool? solarCharge;
}

/// Battery status decoded from endpoint 0x0029 reply (`04`) or push (`05`).
class StrapBatteryStatus {
  const StrapBatteryStatus({
    required this.flags,
    required this.level,
    this.chargeState,
    this.lastFullChargeAt,
    this.lastChargeAt,
    this.lastChargeLevel,
    this.batteryLifeMinutes,
    this.chargeTimeMinutes,
  });

  final int flags;
  final int level;
  final StrapChargeState? chargeState;
  final DateTime? lastFullChargeAt;
  final DateTime? lastChargeAt;
  final int? lastChargeLevel;
  final int? batteryLifeMinutes;
  final int? chargeTimeMinutes;

  bool get isCharging =>
      chargeState == StrapChargeState.charging ||
      chargeState == StrapChargeState.full;
}
