import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'compact_series_packet.g.dart';

/// One compact offset/value packet from a metrics or series route.
@JsonSerializable()
class CompactSeriesPacket {
  const CompactSeriesPacket({
    required this.dayKey,
    required this.startTime,
    required this.offsets,
    required this.values,
    this.metric,
  });

  final String dayKey;

  @UtcDateTimeConverter()
  final DateTime startTime;

  /// Seconds added to [startTime] for each sample.
  final List<int> offsets;
  final List<num> values;

  /// Present on the series route only.
  final String? metric;

  factory CompactSeriesPacket.fromJson(Map<String, dynamic> json) =>
      _$CompactSeriesPacketFromJson(json);

  Map<String, dynamic> toJson() => _$CompactSeriesPacketToJson(this);
}
