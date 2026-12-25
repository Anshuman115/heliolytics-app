import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:synchronized/synchronized.dart';

import 'package:heliolytics/data/models/goals.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/api_service.dart';

/// The saved goals, their ranges and the 30-day suggestions from
/// `GET /api/goals`, and their write.
class GoalsService extends ApiService {
  GoalsService(super.server, {super.dio, super.policy});

  static const String path = '/api/goals';

  final Lock _writeLock = Lock();

  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// One event per saved write, so open pages can read their targets again.
  Stream<void> get changes => _changes.stream;

  @override
  void onClose() {
    unawaited(_changes.close());
    super.onClose();
  }

  /// The goals as stored, with every range and suggestion.
  Future<Goals> fetch() async {
    final data = await getJsonObject(path);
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
      if (!_changes.isClosed) _changes.add(null);
      return targets;
    });
  }

  /// Stores every goal at once. The server answers 204 with no body. A value
  /// off its range answers 422 `goal_out_of_range` with the limit in the
  /// message, reported here as an [ApiException] carrying that code and
  /// message.
  @visibleForTesting
  Future<void> save(GoalTargets targets) async {
    final request = await buildJsonPut(path, targets.toJson());
    final response = await send(request);
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) return;
    throw ApiException.forResponse(path: path, response: response);
  }

  GoalTargets _merge(Goals fresh, Map<GoalKind, int> changes) {
    int? value(GoalKind kind) => changes[kind] ?? fresh.value(kind);
    final steps = value(GoalKind.steps);
    final sleepMin = value(GoalKind.sleepMin);
    final activeHours = value(GoalKind.activeHours);
    final workoutsPerWeek =
        fresh.workoutsPerWeek ??
        fresh.suggested?.workoutsPerWeek ??
        fresh.limits.workoutsPerWeek.min;
    final activeKcal = value(GoalKind.activeKcal);
    if (steps == null ||
        sleepMin == null ||
        activeHours == null ||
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
