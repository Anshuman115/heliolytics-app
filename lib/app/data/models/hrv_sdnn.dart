import 'package:json_annotation/json_annotation.dart';

part 'hrv_sdnn.g.dart';

/// The served SDNN summary for one day, read from `hrvSdnn` on daily metrics.
///
/// Every value is nullable: a missing field means the server did not serve it,
/// and the screen shows its dash. The 7 and 30 day values cover the selected
/// day and the preceding 6 or 29 days.
@JsonSerializable()
class HrvSdnn {
  const HrvSdnn({
    this.todayMs,
    this.avg7Ms,
    this.avg30Ms,
    this.days7,
    this.days30,
    this.min7Ms,
    this.max7Ms,
    this.min30Ms,
    this.max30Ms,
    this.usualLow7Ms,
    this.usualHigh7Ms,
    this.usualLow30Ms,
    this.usualHigh30Ms,
  });

  /// The latest valid SDNN sample on the selected day.
  final double? todayMs;
  final double? avg7Ms;
  final double? avg30Ms;
  final int? days7;
  final int? days30;
  final double? min7Ms;
  final double? max7Ms;
  final double? min30Ms;
  final double? max30Ms;

  /// The server's personal usual range, not the observed minimum and maximum.
  final double? usualLow7Ms;
  final double? usualHigh7Ms;
  final double? usualLow30Ms;
  final double? usualHigh30Ms;

  factory HrvSdnn.fromJson(Map<String, dynamic> json) =>
      _$HrvSdnnFromJson(json);

  Map<String, dynamic> toJson() => _$HrvSdnnToJson(this);
}
