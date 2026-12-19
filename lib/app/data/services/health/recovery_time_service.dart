import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The recovery the newest workout still needs, from
/// `GET /api/recovery-time`.
class RecoveryTimeService extends ApiService {
  RecoveryTimeService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/recovery-time';

  Future<RecoveryTime> fetchDay(String dayKey) async {
    final data = await getJsonObject(path, query: {'date': dayKey});
    return parseModel(path, () => RecoveryTime.fromJson(data));
  }
}
