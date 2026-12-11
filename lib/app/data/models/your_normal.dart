import 'package:json_annotation/json_annotation.dart';

part 'your_normal.g.dart';

/// How many nights of the baseline are scored, out of how many settle it.
@JsonSerializable()
class YourNormalBaseline {
  const YourNormalBaseline({required this.nights, required this.of});

  final int nights;
  final int of;

  bool get isSettled => of > 0 && nights >= of;

  factory YourNormalBaseline.fromJson(Map<String, dynamic> json) =>
      _$YourNormalBaselineFromJson(json);

  Map<String, dynamic> toJson() => _$YourNormalBaselineToJson(this);
}

/// One signal's value against the last 30 nights.
@JsonSerializable()
class YourNormalSignal {
  const YourNormalSignal({
    required this.id,
    this.label,
    this.today,
    this.low,
    this.high,
    this.previousLow,
    this.previousHigh,
    this.nightsCounted,
    this.partialNights,
  });

  final String id;
  final String? label;
  final double? today;

  /// The usual band over the last 30 nights; null while it is still building.
  final double? low;
  final double? high;

  final double? previousLow;
  final double? previousHigh;
  final int? nightsCounted;
  final int? partialNights;

  /// True when the signal has a value and both band edges.
  bool get hasBand => today != null && low != null && high != null;

  factory YourNormalSignal.fromJson(Map<String, dynamic> json) =>
      _$YourNormalSignalFromJson(json);

  Map<String, dynamic> toJson() => _$YourNormalSignalToJson(this);
}

/// `GET /api/your-normal?date=YYYY-MM-DD`: each overnight signal against the
/// user's own usual band, plus how far the baseline has been built.
@JsonSerializable()
class YourNormal {
  const YourNormal({
    required this.dayKey,
    required this.baseline,
    this.signals = const [],
  });

  final String dayKey;
  final YourNormalBaseline baseline;
  @JsonKey(required: true)
  final List<YourNormalSignal> signals;

  YourNormalSignal? signal(String id) {
    for (final entry in signals) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  factory YourNormal.fromJson(Map<String, dynamic> json) =>
      _$YourNormalFromJson(json);

  Map<String, dynamic> toJson() => _$YourNormalToJson(this);
}

/// Where one reading sits against the user's usual band for its signal.
enum NormalZone { below, inside, above }

/// The in and out of range rule Health metrics reads: a reading on either
/// band edge is inside. Null while the signal has not built a band yet.
NormalZone? normalZone(double value, YourNormalSignal signal) {
  final low = signal.low;
  final high = signal.high;
  if (low == null || high == null) return null;
  if (value < low) return NormalZone.below;
  if (value > high) return NormalZone.above;
  return NormalZone.inside;
}
