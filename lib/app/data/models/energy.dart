import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'energy.g.dart';

/// The dot weight the server gives one morning on the 30-day strip: full,
/// some or low. Absent until the server sends it.
enum EnergyWakingBand {
  @JsonValue('full')
  full,
  @JsonValue('some')
  some,
  @JsonValue('low')
  low;
}

/// One point of the day's energy curve, every five minutes.
@JsonSerializable()
class EnergyPoint {
  const EnergyPoint({required this.ts, required this.value});

  @UtcDateTimeConverter()
  final DateTime ts;
  final int value;

  factory EnergyPoint.fromJson(Map<String, dynamic> json) =>
      _$EnergyPointFromJson(json);

  Map<String, dynamic> toJson() => _$EnergyPointToJson(this);
}

/// The points the day spent moving, on stress and awake.
@JsonSerializable()
class EnergyDrainSplit {
  const EnergyDrainSplit({this.movement, this.stress, this.awake});

  final int? movement;
  final int? stress;
  final int? awake;

  factory EnergyDrainSplit.fromJson(Map<String, dynamic> json) =>
      _$EnergyDrainSplitFromJson(json);

  Map<String, dynamic> toJson() => _$EnergyDrainSplitToJson(this);
}

/// The points the night refilled in sleep and calm rest.
@JsonSerializable()
class EnergyRechargeSplit {
  const EnergyRechargeSplit({this.sleep, this.calmRest});

  final int? sleep;
  final int? calmRest;

  factory EnergyRechargeSplit.fromJson(Map<String, dynamic> json) =>
      _$EnergyRechargeSplitFromJson(json);

  Map<String, dynamic> toJson() => _$EnergyRechargeSplitToJson(this);
}

/// The steps a usual workout of one sport adds, for Today Moments.
@JsonSerializable()
class EnergyWorkoutProjection {
  const EnergyWorkoutProjection({
    required this.sportId,
    required this.steps,
    this.workoutsCounted,
  });

  final String sportId;
  final int steps;
  final int? workoutsCounted;

  factory EnergyWorkoutProjection.fromJson(Map<String, dynamic> json) =>
      _$EnergyWorkoutProjectionFromJson(json);

  Map<String, dynamic> toJson() => _$EnergyWorkoutProjectionToJson(this);
}

/// One morning's energy in the last 30 days.
@JsonSerializable()
class EnergyWakingDay {
  const EnergyWakingDay({
    required this.dayKey,
    required this.value,
    this.classification,
  });

  final String dayKey;
  final int value;

  /// The server's dot weight for the 30-day strip; null until it is served.
  @JsonKey(
    unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
    includeIfNull: false,
  )
  final EnergyWakingBand? classification;

  factory EnergyWakingDay.fromJson(Map<String, dynamic> json) =>
      _$EnergyWakingDayFromJson(json);

  Map<String, dynamic> toJson() => _$EnergyWakingDayToJson(this);
}

/// `GET /api/energy?date=YYYY-MM-DD`: the day's energy battery, what refilled
/// it and what drained it, and the value every morning woke with.
@JsonSerializable()
class EnergyDay {
  const EnergyDay({
    required this.dayKey,
    this.now,
    this.recharged,
    this.drained,
    this.series = const [],
    this.drainSplit,
    this.rechargeSplit,
    this.workoutProjection,
    this.waking30 = const [],
    this.firstNight = false,
  });

  final String dayKey;

  /// The battery level now, 0 to 100. Null on the first night, before the
  /// model has a night to recharge from.
  final int? now;
  final int? recharged;
  final int? drained;
  final List<EnergyPoint> series;
  final EnergyDrainSplit? drainSplit;
  final EnergyRechargeSplit? rechargeSplit;
  @JsonKey(includeIfNull: false)
  final EnergyWorkoutProjection? workoutProjection;

  /// The value at each waking, oldest first, ending with [dayKey].
  final List<EnergyWakingDay> waking30;

  /// True while the model has not seen a full night yet.
  final bool firstNight;

  /// The value the day woke with, when [waking30] carries it.
  int? get wakingToday {
    for (final day in waking30) {
      if (day.dayKey == dayKey) return day.value;
    }
    return null;
  }

  factory EnergyDay.fromJson(Map<String, dynamic> json) =>
      _$EnergyDayFromJson(json);

  Map<String, dynamic> toJson() => _$EnergyDayToJson(this);
}
