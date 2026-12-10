import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/core/utils/sport_labels.dart';
import 'package:heliolytics/app/data/models/json_converters.dart';

part 'activity_metric.g.dart';

/// One activity from `GET /api/activities`; [kind] separates recorded
/// workouts from heuristic auto-detected activities.
enum ActivityKind {
  @JsonValue('workout')
  workout,
  @JsonValue('auto')
  auto;

  static ActivityKind fromWire(Object? raw) => switch (raw) {
    'workout' => workout,
    'auto' => auto,
    _ => throw FormatException('Unknown activity kind: $raw'),
  };

  (String, String) get _labels => switch (this) {
    ActivityKind.workout => ('Recorded workout', 'WORKOUT'),
    ActivityKind.auto => ('Auto-detected', 'AUTO SESSION'),
  };

  String get label => _labels.$1;
  String get shortLabel => _labels.$2;
}

@JsonSerializable()
class ActivityMetric {
  const ActivityMetric({
    required this.kind,
    required this.dayKey,
    required this.startedAt,
    required this.endedAt,
    required this.durationSec,
    required this.sportType,
    required this.sportName,
    required this.hasDetail,
    this.id,
    this.calories,
    this.avgHr,
    this.maxHr,
    this.minHr,
    this.steps,
  });

  @JsonKey(fromJson: ActivityKind.fromWire)
  final ActivityKind kind;
  final String dayKey;
  @UtcDateTimeConverter()
  final DateTime startedAt;
  @UtcDateTimeConverter()
  final DateTime endedAt;
  final int durationSec;
  final int sportType;
  @JsonKey(defaultValue: '')
  final String sportName;
  @JsonKey(defaultValue: false)
  final bool hasDetail;

  /// The server's row id, once the list route serves it; it addresses the
  /// detail route.
  @JsonKey(includeIfNull: false)
  final String? id;
  final int? calories;
  final int? avgHr;
  final int? maxHr;
  final int? minHr;
  final int? steps;

  String get title => sportName.isEmpty ? sportLabel(sportType) : sportName;

  factory ActivityMetric.fromJson(Map<String, dynamic> json) =>
      _$ActivityMetricFromJson(json);

  Map<String, dynamic> toJson() => _$ActivityMetricToJson(this);
}
