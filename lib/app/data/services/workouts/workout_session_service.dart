import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/services/api/api_path.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// One live workout, stored with `PUT /api/workouts/{clientId}`.
///
/// The phone owns live state: it sends the session at start, again with
/// progress and again at finish, and repeating the same id overwrites the
/// stored workout.
class WorkoutSessionService extends ApiService {
  WorkoutSessionService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/workouts';

  /// Stores the whole session under [clientId] and returns what the server
  /// stored. In demo mode nothing leaves the phone and the sent session is
  /// returned as stored.
  Future<WorkoutSession> upsert(String clientId, WorkoutSession session) async {
    final route = '$path/${ApiPath.segment(clientId)}';
    if (demo) {
      AppLogger.instance.log('demo: PUT $route');
      return session;
    }
    final request = await buildJsonPut(route, session.toRequestJson(clientId));
    final response = await send(request);
    final data = decodeJsonObject(route, response);
    return parseModel<WorkoutSession>(
      route,
      () => WorkoutSession.fromJson(data),
    );
  }
}
