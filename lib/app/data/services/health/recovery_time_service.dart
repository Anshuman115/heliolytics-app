import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The recovery the newest workout still needs, from
/// `GET /api/recovery-time`.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `recovery-time` fixture. Every other failure is
/// rethrown unchanged.
class RecoveryTimeService extends ApiService {
  RecoveryTimeService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/recovery-time';
  static const String fixture = 'recovery-time';

  Future<RecoveryTime> fetchDay(String dayKey) async {
    final data = await getJsonObjectOrFixture(
      path,
      query: {'date': dayKey},
      fixture: fixture,
    );
    return parseModel(path, () => RecoveryTime.fromJson(data));
  }
}
