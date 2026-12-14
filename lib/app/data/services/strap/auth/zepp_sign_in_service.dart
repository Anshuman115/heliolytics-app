import 'package:heliolytics/app/data/models/zepp_sign_in.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Signing in to a Zepp account to fetch the auth key is a phone capability
/// the app does not have yet. Until it is built, [availability] returns the
/// bundled capability fixture so the entries stay drawn disabled, and
/// [signIn] answers from the account fixture and sends nothing anywhere.
class ZeppSignInService extends ApiService {
  ZeppSignInService(super.config, {super.dio, super.policy, super.signer});

  static const String capability = 'zepp-sign-in';

  /// The fixture the account answer comes from.
  static const String accountCapability = 'zepp-sign-in-account';

  Future<ZeppSignInCapability> availability() async =>
      ZeppSignInCapability.fromJson(await capabilityFixture(capability));

  /// Signs in once and returns the straps on the account. The email and
  /// password are read for this call only; nothing keeps or logs them. A
  /// refused password throws [ZeppWrongPassword] and an unreachable Zepp
  /// throws [ZeppNoConnection].
  ///
  /// The fixture answers for any credentials. Outside debug builds and tests
  /// it throws `CapabilityUnavailable`.
  Future<ZeppAccount> signIn({
    required String email,
    required String password,
  }) async {
    final data = await capabilityFixture(accountCapability);
    return parseModel(accountCapability, () => ZeppAccount.fromJson(data));
  }
}
