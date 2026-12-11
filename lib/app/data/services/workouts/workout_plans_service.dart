import 'package:heliolytics/app/data/models/interval_plan.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Saved interval plans on the server, at most ten per user.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `workout-plans` fixture. Every other failure is
/// rethrown unchanged.
class WorkoutPlansService extends ApiService {
  WorkoutPlansService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/workout-plans';
  static const String fixture = 'workout-plans';

  /// The saved plans, newest first.
  Future<List<IntervalPlan>> fetch() async {
    final data = await getJsonObjectOrFixture(path, fixture: fixture);
    return parseModel(path, () {
      final rows = requireList(data, 'plans', path);
      return [
        for (final row in rows)
          IntervalPlan.fromJson(Map<String, dynamic>.from(row as Map)),
      ];
    });
  }

  /// Stores [plan] and returns the plan the server stored, with its id.
  Future<IntervalPlan> save(IntervalPlan plan) async {
    final request = await buildJsonPost(path, plan.toJson());
    final response = await send(request, await requireApiKey());
    final data = decodeJsonObject(path, response);
    return parseModel(path, () => IntervalPlan.fromJson(data));
  }
}
