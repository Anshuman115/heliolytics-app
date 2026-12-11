import 'package:heliolytics/app/data/models/check_in.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_path.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The day's check-in from `GET /api/check-ins` and its answer write.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `check-ins` fixture. Every other failure is
/// rethrown unchanged.
class CheckInsService extends ApiService {
  CheckInsService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/check-ins';
  static const String fixture = 'check-ins';

  /// The answer stored for [dayKey].
  Future<CheckIn> fetchDay(String dayKey) async {
    final data = await getJsonObjectOrFixture(
      path,
      query: {'date': dayKey},
      fixture: fixture,
    );
    return parseModel(path, () => CheckIn.fromJson(data));
  }

  /// Stores [score] as the answer for [dayKey]. The same call edits an answer
  /// already stored. Any 2xx outcome counts as saved.
  Future<void> save(String dayKey, int score) async {
    final writePath = '$path/${ApiPath.day(dayKey)}';
    final request = await buildJsonPut(writePath, {'score': score});
    final response = await send(request, await requireApiKey());
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) return;
    throw ApiException.forResponse(path: writePath, response: response);
  }
}
