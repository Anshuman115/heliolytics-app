import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'check_in.g.dart';

/// `GET /api/check-ins`: the day's answer on the Feel scale with the time the
/// server stored it. One answer per day; the same write edits it.
///
/// A day without an answer carries null [score] and null [answeredAt].
@JsonSerializable()
class CheckIn {
  const CheckIn({required this.dayKey, this.score, this.answeredAt});

  /// The Asia/Kolkata day the answer belongs to.
  final String dayKey;

  /// The answer from 1 to 5: 1 Poor, 2 Low, 3 OK, 4 Good, 5 Great; null when
  /// the day has no answer yet.
  @JsonKey(includeIfNull: false)
  final int? score;

  /// When the answer arrived at the server; null when there is none.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? answeredAt;

  /// True when the day has an answer the Feel scale can mark.
  bool get isScored {
    final value = score;
    return value != null && value >= 1 && value <= 5;
  }

  factory CheckIn.fromJson(Map<String, dynamic> json) =>
      _$CheckInFromJson(json);

  Map<String, dynamic> toJson() => _$CheckInToJson(this);
}
