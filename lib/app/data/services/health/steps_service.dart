import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The day's steps by hour from `GET /api/steps`.
class StepsService extends ApiService {
  StepsService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/steps';

  Future<StepsDay> fetchDay(String dayKey) async {
    final data = await getJsonObject(path, query: {'date': dayKey});
    return parseModel(path, () => StepsDay.fromJson(data));
  }
}
