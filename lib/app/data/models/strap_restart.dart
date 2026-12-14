import 'package:json_annotation/json_annotation.dart';

part 'strap_restart.g.dart';

/// What Strap › Manage strap › Strap actions shows while the strap restarts.
///
/// The app has no strap restart command, so the `strap-restart` capability
/// supplies the time the page draws as "Back in about 30 s".
@JsonSerializable()
class StrapRestart {
  const StrapRestart({required this.backInSeconds});

  /// How long a restart takes, in seconds.
  final int backInSeconds;

  factory StrapRestart.fromJson(Map<String, dynamic> json) =>
      _$StrapRestartFromJson(json);

  Map<String, dynamic> toJson() => _$StrapRestartToJson(this);
}
