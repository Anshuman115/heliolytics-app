import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The user's own usual ranges from `GET /api/your-normal`.
class YourNormalService extends ApiService {
  YourNormalService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/your-normal';

  Future<YourNormal> fetchDay(String dayKey) async {
    final data = await getJsonObject(path, query: {'date': dayKey});
    return parseModel(path, () => YourNormal.fromJson(data));
  }
}
