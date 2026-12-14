import 'package:json_annotation/json_annotation.dart';

part 'strap_off_body_reminder.g.dart';

/// The off-body reminder setting on the strap and the phone.
///
/// No off-body protocol exists yet, so every value comes from the
/// `strap-off-body-reminder` capability fixture, not from the strap. [buzz]
/// is whether the strap buzzes when it leaves the wrist; the phone note is
/// whether the phone shows its own note. [onWristAt] is when the strap was
/// last seen on the wrist, as an ISO-8601 instant, when the strap reported
/// one.
@JsonSerializable()
class StrapOffBodyReminder {
  const StrapOffBodyReminder({
    required this.buzz,
    required this.phoneNote,
    @JsonKey(includeIfNull: false) this.onWristAt,
  });

  /// Whether the strap buzzes once when it leaves the wrist.
  final bool buzz;

  /// Whether the phone shows its "Strap is off" note.
  final bool phoneNote;

  /// When the strap was last seen on the wrist, as an ISO-8601 instant.
  @JsonKey(includeIfNull: false)
  final String? onWristAt;

  /// Copies the setting with the given changes.
  StrapOffBodyReminder copyWith({
    bool? buzz,
    bool? phoneNote,
    String? onWristAt,
  }) => StrapOffBodyReminder(
    buzz: buzz ?? this.buzz,
    phoneNote: phoneNote ?? this.phoneNote,
    onWristAt: onWristAt ?? this.onWristAt,
  );

  factory StrapOffBodyReminder.fromJson(Map<String, dynamic> json) =>
      _$StrapOffBodyReminderFromJson(json);

  Map<String, dynamic> toJson() => _$StrapOffBodyReminderToJson(this);
}
