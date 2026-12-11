import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// This week's goal, the weekly streak, the personal bests, the next badge and
/// the badge count from `GET /api/rewards`.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `rewards` fixture. Every other failure is rethrown
/// unchanged.
class RewardsService extends ApiService {
  RewardsService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/rewards';
  static const String fixture = 'rewards';

  Future<Rewards> fetch() async {
    final data = await getJsonObjectOrFixture(path, fixture: fixture);
    return parseModel(path, () => Rewards.fromJson(data));
  }
}
