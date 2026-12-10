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

/// One readiness contributor on the wire: the value the score used and its
/// distance from the 30-day baseline center. A missing input is null.
@JsonSerializable()
class ReadinessContributor {
  const ReadinessContributor({
    required this.name,
    this.value,
    this.delta,
  });

  final String name;
  final double? value;
  final double? delta;

  factory ReadinessContributor.fromJson(Map<String, dynamic> json) =>
      _$ReadinessContributorFromJson(json);

  Map<String, dynamic> toJson() => _$ReadinessContributorToJson(this);
}

/// Readiness explanation. The client never computes a score.
@JsonSerializable()
class ReadinessComponents {
  const ReadinessComponents({
    required this.status,
    required this.baselineNights,
    this.flags = const [],
    this.contributors = const [],
  });

  @JsonKey(fromJson: ReadinessStatus.fromWire)
  final ReadinessStatus status;
  final int baselineNights;
  @JsonKey(required: true, disallowNullValue: true)
  final List<String> flags;
  @JsonKey(name: 'components')
  final List<ReadinessContributor> contributors;

  factory ReadinessComponents.fromJson(Map<String, dynamic> json) =>
      _$ReadinessComponentsFromJson(json);

  Map<String, dynamic> toJson() => _$ReadinessComponentsToJson(this);
}
