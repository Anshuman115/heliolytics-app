import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/compact_series_packet.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/json_converters.dart';

part 'hr_detail.g.dart';

/// One heart-rate value with the strap command it came from.
@JsonSerializable()
class HrReading {
  const HrReading({this.bpm, this.sampledAt, this.source});

  final int? bpm;

  @UtcDateTimeConverter()
  final DateTime? sampledAt;

  /// The strap command that recorded the value, e.g. `0x57`.
  final String? source;

  factory HrReading.fromJson(Map<String, dynamic> json) =>
      _$HrReadingFromJson(json);

  Map<String, dynamic> toJson() => _$HrReadingToJson(this);
}

/// The day's heart rate across its minute packets.
@JsonSerializable()
class HrMinuteSummary {
  const HrMinuteSummary({
    this.avgBpm,
    this.minBpm,
    this.maxBpm,
    this.pointCount,
  });

  final int? avgBpm;
  final int? minBpm;
  final int? maxBpm;
  final int? pointCount;

  factory HrMinuteSummary.fromJson(Map<String, dynamic> json) =>
      _$HrMinuteSummaryFromJson(json);

  Map<String, dynamic> toJson() => _$HrMinuteSummaryToJson(this);
}

/// One per-second point of the detail window.
@JsonSerializable()
class HrPoint {
  const HrPoint({required this.bpm, required this.sampledAt, this.source});

  final int bpm;

  @UtcDateTimeConverter()
  final DateTime sampledAt;

  final String? source;

  factory HrPoint.fromJson(Map<String, dynamic> json) =>
      _$HrPointFromJson(json);

  Map<String, dynamic> toJson() => _$HrPointToJson(this);
}

/// The requested ten-minute window, second by second.
@JsonSerializable()
class HrSecondBySecond {
  const HrSecondBySecond({
    required this.from,
    required this.to,
    this.maxBpm,
    this.minBpm,
    this.points = const [],
  });

  @UtcDateTimeConverter()
  final DateTime from;

  @UtcDateTimeConverter()
  final DateTime to;

  /// The window's own extremes; null until the strap recorded a point.
  final int? maxBpm;
  final int? minBpm;

  @JsonKey(required: true)
  final List<HrPoint> points;

  factory HrSecondBySecond.fromJson(Map<String, dynamic> json) =>
      _$HrSecondBySecondFromJson(json);

  Map<String, dynamic> toJson() => _$HrSecondBySecondToJson(this);
}

/// The two manual spot reading kinds. `0x02` records heart rate, `0x12`
/// records stress.
enum SpotReadingKind { heartRate, stress }

/// One manual reading, kept apart from the continuous line.
@JsonSerializable()
class SpotReading {
  const SpotReading({
    required this.kind,
    required this.sampledAt,
    required this.value,
    this.unit,
    this.source,
  });

  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final SpotReadingKind? kind;

  @UtcDateTimeConverter()
  final DateTime sampledAt;

  final double value;

  final String? unit;
  final String? source;

  factory SpotReading.fromJson(Map<String, dynamic> json) =>
      _$SpotReadingFromJson(json);

  Map<String, dynamic> toJson() => _$SpotReadingToJson(this);
}

/// One day of `GET /api/metrics/hr`, including the optional detail window.
///
/// `latest`, `minuteSummary`, `secondBySecond` and `spotReadings` are null
/// until the server serves them. `spotReadings` being an empty list means the
/// server looked and found none; null means it does not serve the field yet.
@JsonSerializable()
class HrDetail {
  const HrDetail({
    this.days = const [],
    this.latest,
    this.minuteSummary,
    this.secondBySecond,
    this.spotReadings,
  });

  @JsonKey(required: true)
  final List<CompactSeriesPacket> days;
  final HrReading? latest;
  final HrMinuteSummary? minuteSummary;
  final HrSecondBySecond? secondBySecond;
  final List<SpotReading>? spotReadings;

  /// The day's minute samples, expanded from the compact packets.
  List<HeartRateSample> get minuteSamples => [
    for (final packet in days)
      for (var i = 0; i < packet.offsets.length; i++)
        HeartRateSample(
          dayKey: packet.dayKey,
          sampledAt: packet.startTime.add(Duration(seconds: packet.offsets[i])),
          bpm: packet.values[i].toInt(),
        ),
  ];

  factory HrDetail.fromJson(Map<String, dynamic> json) =>
      _$HrDetailFromJson(json);

  Map<String, dynamic> toJson() => _$HrDetailToJson(this);
}
