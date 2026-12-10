import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/json_converters.dart';

part 'heart_rate_day.g.dart';

/// The latest uploaded heart rate of a day.
@JsonSerializable()
class HrLatest {
  const HrLatest({this.bpm, this.sampledAt, this.source});

  final int? bpm;

  @UtcDateTimeConverter()
  final DateTime? sampledAt;
  final String? source;

  factory HrLatest.fromJson(Map<String, dynamic> json) =>
      _$HrLatestFromJson(json);

  Map<String, dynamic> toJson() => _$HrLatestToJson(this);
}

/// The served summary of a day's minute heart rate packets.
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

/// One day of heart rate: the minute packets, the latest reading and the
/// served minute summary.
class HeartRateDay {
  const HeartRateDay({
    required this.samples,
    this.latest,
    this.minuteSummary,
  });

  final List<HeartRateSample> samples;
  final HrLatest? latest;
  final HrMinuteSummary? minuteSummary;
}
