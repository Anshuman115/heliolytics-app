import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/data/services/api/api_path.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// This week's goal, the weekly streak, the personal bests, the next badge and
/// the badge count from `GET /api/rewards`, the badge list from
/// `GET /api/badges` and one best from `GET /api/bests/{kind}`.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `rewards` fixture. Every other failure is rethrown
/// unchanged.
class RewardsService extends ApiService {
  RewardsService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/rewards';
  static const String fixture = 'rewards';

  static const String badgesPath = '/api/badges';
  static const String badgesFixture = 'badges';

  static const String bestsPath = '/api/bests';
  static const String bestFixture = 'bests-kind';

  Future<Rewards> fetch() async {
    final data = await getJsonObjectOrFixture(path, fixture: fixture);
    return parseModel(path, () => Rewards.fromJson(data));
  }

  /// Every badge with its group and progress.
  Future<Badges> fetchBadges() async {
    final data = await getJsonObjectOrFixture(
      badgesPath,
      fixture: badgesFixture,
    );
    return parseModel(badgesPath, () => Badges.fromJson(data));
  }

  /// One personal best, with its day, workout and label.
  Future<PersonalBest> fetchBest(BestKind kind) async {
    final path = '$bestsPath/${ApiPath.segment(kind.wire)}';
    final data = await getJsonObjectOrFixture(path, fixture: bestFixture);
    return parseModel(path, () => PersonalBest.fromJson(data));
  }
}
