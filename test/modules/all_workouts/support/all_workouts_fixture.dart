import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/personal_best.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';

mixin AllWorkoutsServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockAllWorkoutsActivities extends Mock
    with AllWorkoutsServiceLifecycle
    implements ActivitiesService {
  MockAllWorkoutsActivities() {
    when(() => changes).thenAnswer((_) => const Stream<String>.empty());
    when(fetchBests).thenAnswer((_) async => const <PersonalBest>[]);
  }
}

/// 10:00 IST on Monday 30 November 2026.
DateTime allWorkoutsNow() => DateTime.utc(2026, 11, 30, 4, 30);

const String allWorkoutsToday = '2026-11-30';

/// A served activity row, with its day key and IST start.
ActivityMetric allWorkoutsRow({
  String? id = 'act_01J',
  String dayKey = allWorkoutsToday,
  DateTime? startedAt,
  int durationSec = 2700,
  int sportType = 1,
  String sportName = 'Outdoor Running',
  ActivityKind kind = ActivityKind.workout,
  double? trainingLoad,
  double? loadVsUsual,
  bool? auto,
  String? sportId,
}) {
  final start = startedAt ?? DateTime.utc(2026, 11, 30, 1, 40);
  return ActivityMetric(
    kind: kind,
    dayKey: dayKey,
    startedAt: start,
    endedAt: start.add(Duration(seconds: durationSec)),
    durationSec: durationSec,
    sportType: sportType,
    sportName: sportName,
    hasDetail: true,
    id: id,
    trainingLoad: trainingLoad,
    loadVsUsual: loadVsUsual,
    auto: auto,
    sportId: sportId,
  );
}
