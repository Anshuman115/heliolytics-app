import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/core/utils/sport_display.dart';
import 'package:heliolytics/app/data/models/json_converters.dart';
import 'package:heliolytics/app/data/models/sport.dart';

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
    this.distanceM,
    this.sets,
    this.sportId,
    this.trainingLoad,
    this.loadVsUsual,
    this.auto,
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

  /// The workout distance, when the server sends one.
  @JsonKey(includeIfNull: false)
  final double? distanceM;

  /// The number of sets a strength workout logged, when the server sends it.
  @JsonKey(includeIfNull: false)
  final int? sets;

  /// The phone sport id the workout was recorded with; absent for a workout
  /// recorded on the strap alone.
  @JsonKey(includeIfNull: false)
  final String? sportId;

  /// The workout's training load, when the list route serves it.
  @JsonKey(includeIfNull: false)
  final double? trainingLoad;

  /// The load against the usual, as a ratio; above 1 is above usual.
  @JsonKey(includeIfNull: false)
  final double? loadVsUsual;

  /// True for an auto-detected session; absent when the server does not send
  /// the flag.
  @JsonKey(includeIfNull: false)
  final bool? auto;

  String get title => activityTitle(
    sportType: sportType,
    sportName: sportName,
    sportId: sportId,
  );

  /// True for an auto-detected session: the row flag when served, otherwise
  /// the existing kind.
  bool get isAuto => auto ?? kind == ActivityKind.auto;

  /// The catalog sport behind this workout: its phone sport id when the server
  /// sends one, otherwise the sport of its strap type.
  Sport? get sport {
    final id = sportId;
    if (id != null) return sportById(id);
    return sportForStrapType(sportType);
  }

  factory ActivityMetric.fromJson(Map<String, dynamic> json) =>
      _$ActivityMetricFromJson(json);

  Map<String, dynamic> toJson() => _$ActivityMetricToJson(this);
}
