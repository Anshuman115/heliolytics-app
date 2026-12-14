import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'strap_wear_contact.g.dart';

/// Contact quality and the off-body reminder from the `strap-wear-contact`
/// capability fixture. No decoded source exists yet, so contact quality is
/// never inferred from the wear-mode byte.
@JsonSerializable()
class StrapWearContact {
  const StrapWearContact({
    this.contactScore,
    this.weakSince,
    this.reminderEnabled,
    this.reminderBuzzedAt,
  });

  /// Contact on the 1 to 5 scale Pen draws as `Contact 2 of 5`.
  @JsonKey(includeIfNull: false)
  final int? contactScore;

  /// When weak contact started.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? weakSince;

  /// Whether the off-body reminder is on.
  @JsonKey(includeIfNull: false)
  final bool? reminderEnabled;

  /// When the reminder last buzzed; null when it never buzzed.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? reminderBuzzedAt;

  factory StrapWearContact.fromJson(Map<String, dynamic> json) =>
      _$StrapWearContactFromJson(json);

  Map<String, dynamic> toJson() => _$StrapWearContactToJson(this);
}
