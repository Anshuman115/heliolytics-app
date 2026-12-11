import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'deleted_sleep.g.dart';

/// One soft deleted session the user can still restore, from
/// `GET /api/sleep/deleted`.
///
/// The delete keeps the session for seven days: [restoreUntil] is that
/// hold's end.
@JsonSerializable()
class DeletedSleep {
  const DeletedSleep({
    required this.id,
    required this.deletedAt,
    required this.restoreUntil,
    this.dayKey,
    this.start,
    this.end,
    this.nap = false,
    this.score,
  });

  final String id;
  @UtcDateTimeConverter()
  final DateTime deletedAt;

  /// The last moment the session can be restored.
  @UtcDateTimeConverter()
  final DateTime restoreUntil;

  /// The day the session belongs to, for the row's date line.
  @JsonKey(includeIfNull: false)
  final String? dayKey;

  /// The session's own times, as the row lists them.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? start;
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? end;

  /// True for a nap, so the row says so.
  @JsonKey(defaultValue: false)
  final bool nap;

  /// The score the session gets back when restored.
  @JsonKey(includeIfNull: false)
  final int? score;

  /// The time from [start] to [end] in minutes; null while either is missing
  /// or the end is not after the start.
  int? get durationMin {
    final from = start;
    final to = end;
    if (from == null || to == null) return null;
    final minutes = to.difference(from).inMinutes;
    return minutes > 0 ? minutes : null;
  }

  /// Whole days left to restore, from [now]; null once the hold has ended.
  int? daysLeftAt(DateTime now) {
    final minutes = restoreUntil.difference(now.toUtc()).inMinutes;
    if (minutes <= 0) return null;
    return minutes ~/ (24 * 60);
  }

  factory DeletedSleep.fromJson(Map<String, dynamic> json) =>
      _$DeletedSleepFromJson(json);

  Map<String, dynamic> toJson() => _$DeletedSleepToJson(this);
}

/// `GET /api/sleep/deleted`: the soft deleted sessions and how many there are,
/// for the Deleted sleep screen and the Settings and Data counts.
@JsonSerializable()
class DeletedSleepList {
  const DeletedSleepList({required this.count, this.items = const []});

  final int count;
  @JsonKey(required: true, disallowNullValue: true)
  final List<DeletedSleep> items;

  /// True when nothing is waiting to be restored.
  bool get isEmpty => count == 0;

  factory DeletedSleepList.fromJson(Map<String, dynamic> json) =>
      _$DeletedSleepListFromJson(json);

  Map<String, dynamic> toJson() => _$DeletedSleepListToJson(this);
}
