import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/services/api/api_path.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// One live workout, stored with `PUT /api/workouts/{clientId}`.
///
/// The phone owns live state: it sends the session at start, again with
/// progress and again at finish, and repeating the same id overwrites the
/// stored workout. The route is not registered on the server yet, so a
/// missing route is a failure: the live page shows the workout as not saved,
/// never a fixture the server did not store.
class WorkoutSessionService extends ApiService {
  WorkoutSessionService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/workouts';
  static const String fixture = 'workout-session';

  /// Stores the whole session under [clientId] and returns what the server
  /// stored. In demo mode nothing leaves the phone and the bundled
  /// `workout-session` fixture stands in, like every other demo write.
  Future<WorkoutSession> upsert(String clientId, WorkoutSession session) async {
    final route = '$path/${ApiPath.segment(clientId)}';
    if (demo) {
      AppLogger.instance.log('demo: PUT $route');
      return _fixtureSession(route);
    }
    final request = await buildJsonPut(route, session.toRequestJson(clientId));
    final response = await send(request, await requireApiKey());
    final data = decodeJsonObject(route, response);
    return parseModel<WorkoutSession>(
      route,
      () => WorkoutSession.fromJson(data),
    );
  }

  Future<WorkoutSession> _fixtureSession(String route) async {
    final data = await fixtures.route(fixture);
    return parseModel<WorkoutSession>(
      route,
      () => WorkoutSession.fromJson(data),
    );
  }
}
