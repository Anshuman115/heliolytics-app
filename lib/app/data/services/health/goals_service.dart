import 'package:heliolytics/app/data/models/goals.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The saved goals, their ranges and the 30-day suggestions from
/// `GET /api/goals`, and their write.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `goals` fixture. Every other failure is rethrown
/// unchanged.
class GoalsService extends ApiService {
  GoalsService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/goals';
  static const String fixture = 'goals';

  /// The goals as stored, with every range and suggestion.
  Future<Goals> fetch() async {
    final data = await getJsonObjectOrFixture(path, fixture: fixture);
    return parseModel(path, () => Goals.fromJson(data));
  }

  /// Stores every goal at once. Any 2xx outcome counts as saved; a value
  /// outside its range answers 4xx with the limit, reported here as an
  /// [ApiException] carrying the server's message.
  Future<void> save(GoalTargets targets) async {
    final request = await buildJsonPut(path, targets.toJson());
    final response = await send(request, await requireApiKey());
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) return;
    throw ApiException.forResponse(path: path, response: response);
  }
}
