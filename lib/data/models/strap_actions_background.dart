import 'package:json_annotation/json_annotation.dart';

part 'strap_actions_background.g.dart';

/// What this phone can do for the background link on Strap › Manage strap ›
/// Strap actions, and how a reconnect counts its tries.
///
/// The phone has no background-link source yet, so the
/// `strap-actions-background` capability supplies these values in debug builds
/// and tests. The try count and delay are the ones the OpenPencil frames draw.
@JsonSerializable()
class StrapActionsBackground {
  const StrapActionsBackground({
    this.linked,
    this.supported,
    this.reconnectTries,
    this.reconnectDelaySeconds,
  });

  /// True when the background link is on.
  @JsonKey(includeIfNull: false)
  final bool? linked;

  /// True when this phone can keep the link while the app is closed.
  @JsonKey(includeIfNull: false)
  final bool? supported;

  /// How many tries a reconnect makes in all.
  @JsonKey(includeIfNull: false)
  final int? reconnectTries;

  /// The wait between reconnect tries, in seconds.
  @JsonKey(includeIfNull: false)
  final int? reconnectDelaySeconds;

  factory StrapActionsBackground.fromJson(Map<String, dynamic> json) =>
      _$StrapActionsBackgroundFromJson(json);

  Map<String, dynamic> toJson() => _$StrapActionsBackgroundToJson(this);
}
