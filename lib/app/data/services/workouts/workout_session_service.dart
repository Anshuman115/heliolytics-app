import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// One live workout, stored with `PUT /api/workouts/{clientId}`.
///
/// The phone owns live state: it sends the session at start, again with
/// progress and again at finish, and repeating the same id overwrites the
/// stored workout. The route is not registered on the server yet, so a 404
/// without an error body returns the bundled `workout-session` fixture, the
/// session the app draws while the route is missing.
class WorkoutSessionService extends ApiService {
  WorkoutSessionService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/workouts';
  static const String fixture = 'workout-session';

  /// Stores the whole session under [clientId] and returns what the server
  /// stored.
  Future<WorkoutSession> upsert(String clientId, WorkoutSession session) async {
    final route = '$path/${Uri.encodeComponent(clientId)}';
    final request = await buildJsonPut(route, session.toRequestJson(clientId));
    final response = await send(request, await requireApiKey());
    try {
      final data = decodeJsonObject(route, response);
      return parseModel<WorkoutSession>(
        route,
        () => WorkoutSession.fromJson(data),
      );
    } on ApiException catch (error) {
      if (error.type == ApiFailureType.notFound && error.code == null) {
        return await _fixtureSession(route);
      }
      rethrow;
    }
  }

  Future<WorkoutSession> _fixtureSession(String route) async {
    final data = await fixtures.route(fixture);
    return parseModel<WorkoutSession>(
      route,
      () => WorkoutSession.fromJson(data),
    );
  }
}
