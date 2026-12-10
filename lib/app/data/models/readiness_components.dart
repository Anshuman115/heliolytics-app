import 'package:json_annotation/json_annotation.dart';

part 'readiness_components.g.dart';

/// Readiness status reported by the backend for a day.
enum ReadinessStatus {
  @JsonValue('scored')
  scored,
  @JsonValue('calibrating')
  calibrating,
  @JsonValue('no_baseline')
  noBaseline,
  @JsonValue('no_data')
  noData;

  static ReadinessStatus fromWire(Object? raw) => switch (raw) {
    'scored' => scored,
    'calibrating' => calibrating,
    'no_baseline' => noBaseline,
    'no_data' => noData,
    _ => throw FormatException('Unknown readiness status: $raw'),
  };
}

enum ReadinessBand { good, fair, low }

/// Readiness explanation. The client never computes a score.
@JsonSerializable()
class ReadinessComponents {
  const ReadinessComponents({
    required this.status,
    required this.baselineNights,
    this.flags = const [],
  });

  @JsonKey(fromJson: ReadinessStatus.fromWire)
  final ReadinessStatus status;
  final int baselineNights;
  @JsonKey(required: true, disallowNullValue: true)
  final List<String> flags;

  factory ReadinessComponents.fromJson(Map<String, dynamic> json) =>
      _$ReadinessComponentsFromJson(json);

  Map<String, dynamic> toJson() => _$ReadinessComponentsToJson(this);
}
