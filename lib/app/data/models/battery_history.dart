import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'battery_history.g.dart';

/// The server sends a whole number for a percent it can, so accept either.
double? _doubleOrNull(Object? value) => (value as num?)?.toDouble();

/// One battery reading the strap sent on endpoint 0x0029 and the server kept.
@JsonSerializable()
class BatteryHistoryPoint {
  const BatteryHistoryPoint({
    required this.at,
    required this.level,
    this.chargeState,
    this.batteryLifeMin,
    this.chargeTimeMin,
  });

  /// When the strap reported the reading.
  @UtcDateTimeConverter()
  final DateTime at;

  /// Charge in percent.
  final int level;

  /// 0 not charging, 1 charging, 2 full; null when the strap did not send it.
  @JsonKey(includeIfNull: false)
  final int? chargeState;

  /// Estimated minutes of use left, as the strap reported it.
  @JsonKey(includeIfNull: false)
  final int? batteryLifeMin;

  /// Minutes to a full charge, as the strap reported it; null when unknown.
  @JsonKey(includeIfNull: false)
  final int? chargeTimeMin;

  factory BatteryHistoryPoint.fromJson(Map<String, dynamic> json) =>
      _$BatteryHistoryPointFromJson(json);

  Map<String, dynamic> toJson() => _$BatteryHistoryPointToJson(this);
}

/// `GET /api/battery-history?from=YYYY-MM-DD&to=YYYY-MM-DD`: the last 14 days
/// of strap battery readings with the server's drain, charge count and last
/// full charge over that window.
@JsonSerializable()
class BatteryHistory {
  const BatteryHistory({
    required this.from,
    required this.to,
    this.points = const <BatteryHistoryPoint>[],
    this.drainPerDayPct,
    this.charges14,
    this.lastFullChargeAt,
  });

  final String from;
  final String to;
  final List<BatteryHistoryPoint> points;

  /// Percent lost per day over the window; null when the server cannot say.
  @JsonKey(includeIfNull: false, fromJson: _doubleOrNull)
  final double? drainPerDayPct;

  /// How many times the strap was charged in the window.
  @JsonKey(includeIfNull: false)
  final int? charges14;

  /// The latest last-full-charge time the strap reported.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? lastFullChargeAt;

  factory BatteryHistory.fromJson(Map<String, dynamic> json) =>
      _$BatteryHistoryFromJson(json);

  Map<String, dynamic> toJson() => _$BatteryHistoryToJson(this);
}
