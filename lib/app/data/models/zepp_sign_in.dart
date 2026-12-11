import 'package:json_annotation/json_annotation.dart';

part 'zepp_sign_in.g.dart';

/// Whether this build can fetch the strap auth key from a Zepp account.
///
/// The sign-in flow is not built yet, so the bundled
/// `assets/fixtures/capabilities/zepp-sign-in.json` answers until it exists.
@JsonSerializable()
class ZeppSignInCapability {
  const ZeppSignInCapability({required this.available});

  /// True once signing in can return a key for the screen to fill in.
  final bool available;

  factory ZeppSignInCapability.fromJson(Map<String, dynamic> json) =>
      _$ZeppSignInCapabilityFromJson(json);

  Map<String, dynamic> toJson() => _$ZeppSignInCapabilityToJson(this);
}
