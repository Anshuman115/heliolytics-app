import 'package:heliolytics/app/data/models/zepp_sign_in.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Signing in to a Zepp account to fetch the auth key is a phone capability
/// the app does not have yet. Until it is built, [availability] returns the
/// bundled capability fixture so the fixtures report lists it.
class ZeppSignInService extends ApiService {
  ZeppSignInService(super.config, {super.dio, super.policy, super.signer});

  static const String capability = 'zepp-sign-in';

  Future<ZeppSignInCapability> availability() async =>
      ZeppSignInCapability.fromJson(await capabilityFixture(capability));
}
