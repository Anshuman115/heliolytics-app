import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/services/strap/auth/auth_key_validator.dart';

part 'zepp_sign_in.g.dart';

/// Whether this build can fetch the strap auth key from a Zepp account.
///
/// The real sign-in is not built yet, so the bundled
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

/// One strap on a Zepp account: its name, its Bluetooth address and the auth
/// key Zepp holds for it, when it holds one.
@JsonSerializable()
class ZeppDevice {
  const ZeppDevice({required this.name, required this.mac, this.authKey});

  final String name;

  /// The strap's Bluetooth address, as Zepp lists it.
  final String mac;

  /// The key Zepp holds for this strap; null when the account has none.
  @JsonKey(includeIfNull: false)
  final String? authKey;

  /// True when [authKey] is a full key the phone can use: the one validator
  /// the Auth key page and the setup key gate use passes it.
  bool get hasKey =>
      authKey != null && AuthKeyValidator.issue(authKey!) == null;

  factory ZeppDevice.fromJson(Map<String, dynamic> json) =>
      _$ZeppDeviceFromJson(json);

  Map<String, dynamic> toJson() => _$ZeppDeviceToJson(this);
}

/// What a Zepp sign-in returns: the straps on the account.
///
/// Until a real client exists the bundled
/// `assets/fixtures/capabilities/zepp-sign-in-account.json` answers.
@JsonSerializable()
class ZeppAccount {
  const ZeppAccount({required this.devices});

  final List<ZeppDevice> devices;

  /// The first strap with a usable key, or null when none has one. OpenPencil draws
  /// one strap, so the first keyed one is the one used.
  ZeppDevice? get keyedDevice {
    for (final device in devices) {
      if (device.hasKey) return device;
    }
    return null;
  }

  factory ZeppAccount.fromJson(Map<String, dynamic> json) =>
      _$ZeppAccountFromJson(json);

  Map<String, dynamic> toJson() => _$ZeppAccountToJson(this);
}

/// Why a Zepp sign-in gave no account. It carries no message and no request
/// data, so printing or logging it cannot leak what the user typed.
sealed class ZeppSignInFailure implements Exception {
  const ZeppSignInFailure();
}

/// Zepp refused the email and password.
final class ZeppWrongPassword extends ZeppSignInFailure {
  const ZeppWrongPassword();
}

/// Zepp could not be reached.
final class ZeppNoConnection extends ZeppSignInFailure {
  const ZeppNoConnection();
}
