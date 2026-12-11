import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:synchronized/synchronized.dart';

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

  final Lock _writeLock = Lock();

  /// The goals as stored, with every range and suggestion.
  Future<Goals> fetch() async {
    final data = await getJsonObjectOrFixture(path, fixture: fixture);
    return parseModel(path, () => Goals.fromJson(data));
  }

  /// Stores [changes] on top of the goals as they are stored now and answers
  /// the targets sent.
  ///
  /// Writes from this service run one at a time: each one reads the goals
  /// first, so a target the change does not name keeps the value stored at
  /// that moment. The lock orders writes from this service instance only; an
  /// edit from another device can still land between this read and its write.
  Future<GoalTargets> update(Map<GoalKind, int> changes) {
    return _writeLock.synchronized(() async {
      final fresh = await fetch();
      final targets = _merge(fresh, changes);
      await save(targets);
      return targets;
    });
  }

  /// Stores every goal at once. Any 2xx outcome counts as saved; a value
  /// outside its range answers 4xx with the limit, reported here as an
  /// [ApiException] carrying the server's message.
  @visibleForTesting
  Future<void> save(GoalTargets targets) async {
    final request = await buildJsonPut(path, targets.toJson());
    final response = await send(request, await requireApiKey());
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) return;
    throw ApiException.forResponse(path: path, response: response);
  }

  GoalTargets _merge(Goals fresh, Map<GoalKind, int> changes) {
    int? value(GoalKind kind) => changes[kind] ?? fresh.value(kind);
    final steps = value(GoalKind.steps);
    final sleepMin = value(GoalKind.sleepMin);
    final activeHours = value(GoalKind.activeHours);
    final workoutsPerWeek = value(GoalKind.workoutsPerWeek);
    final activeKcal = value(GoalKind.activeKcal);
    if (steps == null ||
        sleepMin == null ||
        activeHours == null ||
        workoutsPerWeek == null ||
        activeKcal == null) {
      throw StateError('every goal must have a value before a write');
    }
    return GoalTargets(
      steps: steps,
      sleepMin: sleepMin,
      activeHours: activeHours,
      workoutsPerWeek: workoutsPerWeek,
      activeKcal: activeKcal,
    );
  }
}
