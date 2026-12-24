import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/activity_detail.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/models/recovery_time.dart';
import 'package:heliolytics/data/models/recovery_time_summary.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/modules/activity/controllers/activity_controller.dart';

import '../../../support/hr_zones_support.dart';

/// Saturday 6 December 2026, the day the OpenPencil frames draw.
const String activityDay = '2026-12-06';

/// 07:10 IST, the run's start.
final DateTime activityStart = DateTime.utc(2026, 12, 6, 1, 40);

/// 07:52 IST, the run's end.
final DateTime activityEnd = DateTime.utc(2026, 12, 6, 2, 22, 18);

/// 18:05 IST, the auto session's start.
final DateTime activityWalkStart = DateTime.utc(2026, 12, 6, 12, 35);

/// 18:40 IST, the auto session's end.
final DateTime activityWalkEnd = DateTime.utc(2026, 12, 6, 13, 10);

/// 19:30 IST, the yoga session's start.
final DateTime activityYogaStart = DateTime.utc(2026, 12, 6, 14);

/// 20:15 IST, the yoga session's end.
final DateTime activityYogaEnd = DateTime.utc(2026, 12, 6, 14, 45);

class _MockActivities extends Mock implements ActivitiesService {
  _MockActivities() {
    when(() => changes).thenAnswer((_) => const Stream<String>.empty());
  }
}

class _MockSeries extends Mock implements MetricSeriesService {}

class _MockNotes extends Mock implements NotesService {}

class MockRecoverySummary extends Mock implements RecoveryTimeSummaryService {}

/// The workout slot the fixture notes answer.
const String activitySlot = 'day-details.activity.act_01J';

/// A [DayNotes] answer with [text] at the workout's slot, or no line.
DayNotes notesWith(String? text, {String id = 'act_01J'}) => DayNotes(
  dayKey: activityDay,
  notes: {if (text != null) 'day-details.activity.$id': text},
);

/// Puts an [ActivityController] over mock services for one Activity OpenPencil
/// state.
class ActivityViewFixture {
  final _MockActivities _activities = _MockActivities();
  final _MockSeries _series = _MockSeries();
  final _MockNotes _notesService = _MockNotes();

  /// The recovery summary read; answers an empty day until a test stubs it.
  final MockRecoverySummary recovery = MockRecoverySummary();

  ActivityViewFixture() {
    when(() => recovery.fetchDay(any())).thenAnswer(
      (_) async => const RecoveryTimeSummary(
        dayKey: activityDay,
        recovery: RecoveryTime(dayKey: activityDay),
      ),
    );
  }

  DayNotes _dayNotes = notesWith(null);
  Object? _notesError;

  /// Opens the page for the workout of the day, the way the Activity tab does.
  void daily() => _stub(
    activities: [_row()],
    detail: _runDetail(
      originalStart: activityStart.subtract(const Duration(minutes: 5)),
      originalEnd: activityEnd.add(const Duration(minutes: 3)),
    ),
    samples: _samples(),
    note: 'negative split',
  );

  /// Sets the server's line for the workout, or clears it with null.
  void withNote(String? text, {String id = 'act_01J'}) =>
      _dayNotes = notesWith(text, id: id);

  /// Makes the notes request fail; the screen still loads.
  void failNotes(Object error) => _notesError = error;

  /// Fails unless the page asked for the day's notes.
  void verifyNotesFetched() => verify(
    () => _notesService.fetchDay(activityDay),
  ).called(greaterThanOrEqualTo(1));

  /// A strap workout (served id `w...`) whose detail carries a recovery window
  /// and a heart-rate drop, or null for either.
  void strapRecovery({int? recoveryHours = 29, int? hrDropBpm = 37}) => _stub(
    activities: [_row(id: strapActivityId)],
    detail: _runDetail(
      id: strapActivityId,
      recoveryHours: recoveryHours,
      hrDropBpm: hrDropBpm,
    ),
    samples: _samples(),
  );

  /// A recovery summary that serves [hours] for the strap workout.
  static RecoveryTimeSummary recoverySummaryFor(int hours) =>
      RecoveryTimeSummary(
        dayKey: activityDay,
        recovery: RecoveryTime(
          dayKey: activityDay,
          workoutId: strapActivityId,
          windowHours: hours,
          hoursLeft: hours - 1,
        ),
        workouts: [
          RecoveryWorkout(
            id: strapActivityId,
            kind: ActivityKind.workout,
            title: 'Outdoor Running',
            endedAt: activityEnd,
            recoveryHours: hours,
          ),
        ],
      );

  /// An auto-detected walking session.
  void autoWalking() => _stub(
    activities: [
      _row(
        id: autoActivityId,
        kind: ActivityKind.auto,
        sportName: 'Walking',
        start: activityWalkStart,
        end: activityWalkEnd,
        durationSec: 2112,
        avgHr: 104,
        maxHr: 122,
        minHr: 88,
        calories: 168,
        steps: 3940,
      ),
    ],
    detail: _runDetail(
      id: autoActivityId,
      kind: ActivityKind.auto,
      sportName: 'Walking',
      start: activityWalkStart,
      end: activityWalkEnd,
      durationSec: 2112,
      avgHr: 104,
      maxHr: 122,
      minHr: 88,
      calories: 168,
      zones: const [
        ActivityZone(zone: 0, sec: 169),
        ActivityZone(zone: 1, sec: 718),
        ActivityZone(zone: 2, sec: 971),
        ActivityZone(zone: 3, sec: 254),
        ActivityZone(zone: 4, sec: 0),
        ActivityZone(zone: 5, sec: 0),
      ],
    ),
    samples: _samples(),
    note: 'the long way home',
    noteId: autoActivityId,
  );

  /// A manual entry: the summary is all the server has.
  void manualSummary() => _stub(
    activities: [
      _row(
        id: manualActivityId,
        avgHr: null,
        maxHr: null,
        minHr: null,
        hasDetail: false,
      ),
    ],
  );

  /// A phone-recorded workout whose heart rate never arrived.
  void phoneNoHeartRate() => _stub(
    activities: [
      _row(
        id: phoneActivityId,
        avgHr: null,
        maxHr: null,
        minHr: null,
        sportType: 0,
      ),
    ],
    detail: _runDetail(
      id: phoneActivityId,
      avgHr: null,
      maxHr: null,
      minHr: null,
      sportType: 0,
      zones: const [],
    ),
    note: 'no pulse, no zones',
    noteId: phoneActivityId,
  );

  /// A yoga session that barely left the low zones.
  void yoga() => _stub(
    activities: [
      _row(
        sportName: 'Yoga',
        start: activityYogaStart,
        end: activityYogaEnd,
        durationSec: 2700,
        avgHr: 88,
        maxHr: 112,
        minHr: 64,
        calories: 210,
        steps: 120,
      ),
    ],
    detail: _runDetail(
      sportName: 'Yoga',
      start: activityYogaStart,
      end: activityYogaEnd,
      durationSec: 2700,
      avgHr: 88,
      maxHr: 112,
      minHr: 64,
      calories: 210,
      zones: const [
        ActivityZone(zone: 0, sec: 594),
        ActivityZone(zone: 1, sec: 1296),
        ActivityZone(zone: 2, sec: 810),
        ActivityZone(zone: 3, sec: 0),
        ActivityZone(zone: 4, sec: 0),
        ActivityZone(zone: 5, sec: 0),
      ],
    ),
    samples: _samples(),
  );

  /// A phone-recorded elliptical: the catalog id titles it and picks its
  /// indoor cardio layout, with sportType 0 and no sport name.
  void phoneElliptical() => _stub(
    activities: [
      _row(
        sportType: 0,
        sportName: '',
        sportId: 'elliptical',
        durationSec: 1800,
        steps: 0,
      ),
    ],
    detail: _runDetail(
      sportType: 0,
      sportName: '',
      sportId: 'elliptical',
      durationSec: 1800,
      zones: const [
        ActivityZone(zone: 1, sec: 300),
        ActivityZone(zone: 2, sec: 600),
        ActivityZone(zone: 3, sec: 600),
        ActivityZone(zone: 4, sec: 300),
        ActivityZone(zone: 5, sec: 0),
      ],
    ),
    samples: _samples(),
  );

  /// A phone-recorded mind-body workout, titled and laid out by its catalog
  /// sport id despite sportType 0.
  void phonePilates() => _stub(
    activities: [
      _row(
        sportType: 0,
        sportName: '',
        sportId: 'pilates',
        durationSec: 1800,
        steps: 0,
      ),
    ],
    detail: _runDetail(
      sportType: 0,
      sportName: '',
      sportId: 'pilates',
      durationSec: 1800,
      zones: const [
        ActivityZone(zone: 1, sec: 1200),
        ActivityZone(zone: 2, sec: 600),
      ],
    ),
    samples: _samples(),
  );

  /// The strap saved the session but no heart-rate trace.
  void noHr() => _stub(
    activities: [
      _row(id: strapActivityId, avgHr: null, maxHr: null, minHr: null),
    ],
    detail: _runDetail(
      id: strapActivityId,
      avgHr: null,
      maxHr: null,
      minHr: null,
      zones: const [],
    ),
  );

  /// Heart rate came without zone dwell.
  void noZones() => _stub(
    activities: [_row()],
    detail: _runDetail(zones: const []),
    samples: _samples(),
  );

  /// No heart rate edge, calories or steps were recorded.
  void noKeyStats() => _stub(
    activities: [_row(maxHr: null, minHr: null, calories: null, steps: null)],
    detail: _runDetail(maxHr: null, minHr: null, calories: null),
    samples: _samples(),
  );

  /// The strap logged a session without a trace at all: the list row names no
  /// detail, so the route is never asked.
  void noDetail() =>
      _stub(activities: [_row(hasDetail: false, id: strapActivityId)]);

  /// The day holds no activity to open.
  void unavailable() => _stub(activities: const []);

  /// A day whose only session was auto-detected, so the page opens it.
  void autoOnly() => _stub(
    activities: [
      _row(id: autoActivityId, kind: ActivityKind.auto, hasDetail: false),
    ],
  );

  void error() {
    when(() => _activities.fetchDay(activityDay)).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/activities',
      ),
    );
  }

  void loading() {
    final pending = Completer<List<ActivityMetric>>();
    when(
      () => _activities.fetchDay(activityDay),
    ).thenAnswer((_) => pending.future);
  }

  /// Makes the day's list fail.
  void failDay(Object error) {
    when(() => _activities.fetchDay(activityDay)).thenThrow(error);
  }

  /// Makes the day's heart-rate read fail.
  void failHeartRate(Object error) {
    when(
      () => _series.fetchHeartRateForDay(activityDay),
    ).thenAnswer((_) async => throw error);
  }

  /// Makes the workout detail fail.
  void failDetail(Object error) {
    when(() => _activities.fetchDetail(any())).thenThrow(error);
  }

  /// Fails if the page asked the detail route at all.
  void verifyNoDetailFetch() =>
      verifyNever(() => _activities.fetchDetail(any()));

  ActivityController put({
    ActivityMetric? activity,
    HrZoneProfile profile = testHrZoneProfile,
  }) {
    when(() => _notesService.fetchDay(activityDay)).thenAnswer((_) async {
      final error = _notesError;
      if (error != null) throw error;
      return _dayNotes;
    });
    final controller = ActivityController(
      dayKey: activityDay,
      activity: activity,
      activities: _activities,
      series: _series,
      notes: _notesService,
      zones: resolvedHrZones(profile),
      recovery: recovery,
    );
    Get.put(controller);
    return controller;
  }

  void _stub({
    required List<ActivityMetric> activities,
    ActivityDetail? detail,
    List<HeartRateSample> samples = const <HeartRateSample>[],
    String? note,
    String noteId = 'act_01J',
  }) {
    withNote(note, id: noteId);
    when(
      () => _activities.fetchDay(activityDay),
    ).thenAnswer((_) async => activities);
    if (detail != null) {
      when(
        () => _activities.fetchDetail(any()),
      ).thenAnswer((_) async => detail);
    }
    when(
      () => _series.fetchHeartRateForDay(activityDay),
    ).thenAnswer((_) async => samples);
  }
}

const String manualActivityId = 'man_0123456789abcdef';
const String phoneActivityId = 'act_0123456789abcdef';
const String strapActivityId = 'w1733000000';
const String autoActivityId = 'u1733000000';

ActivityMetric _row({
  String? id = 'act_01J',
  ActivityKind kind = ActivityKind.workout,
  String sportName = 'Outdoor Running',
  DateTime? start,
  DateTime? end,
  int durationSec = 2538,
  int? avgHr = 148,
  int? maxHr = 176,
  int? minHr = 98,
  int? calories = 412,
  int? steps = 6120,
  bool hasDetail = true,
  int sportType = 1,
  String? sportId,
}) => ActivityMetric(
  id: id,
  kind: kind,
  dayKey: activityDay,
  startedAt: start ?? activityStart,
  endedAt: end ?? activityEnd,
  durationSec: durationSec,
  sportType: sportType,
  sportName: sportName,
  sportId: sportId,
  hasDetail: hasDetail,
  calories: calories,
  avgHr: avgHr,
  maxHr: maxHr,
  minHr: minHr,
  steps: steps,
);

ActivityDetail _runDetail({
  String id = 'act_01J',
  ActivityKind kind = ActivityKind.workout,
  String sportName = 'Outdoor Running',
  DateTime? start,
  DateTime? end,
  int durationSec = 2538,
  int? avgHr = 148,
  int? maxHr = 176,
  int? minHr = 98,
  int? calories = 412,
  int sportType = 1,
  String? sportId,
  DateTime? originalStart,
  DateTime? originalEnd,
  int? recoveryHours,
  int? hrDropBpm,
  List<ActivityZone> zones = const [
    ActivityZone(zone: 0, sec: 60),
    ActivityZone(zone: 1, sec: 200),
    ActivityZone(zone: 2, sec: 540),
    ActivityZone(zone: 3, sec: 960),
    ActivityZone(zone: 4, sec: 600),
    ActivityZone(zone: 5, sec: 180),
  ],
}) => ActivityDetail(
  id: id,
  kind: kind,
  dayKey: activityDay,
  startedAt: start ?? activityStart,
  endedAt: end ?? activityEnd,
  durationSec: durationSec,
  sportType: sportType,
  sportName: sportName,
  sportId: sportId,
  originalStart: originalStart,
  originalEnd: originalEnd,
  hasDetail: true,
  calories: calories,
  avgHr: avgHr,
  maxHr: maxHr,
  minHr: minHr,
  recoveryHours: recoveryHours,
  hrDropBpm: hrDropBpm,
  zones: zones,
);

/// The run's heart rate, one sample every 127 seconds between 98 and 176 bpm.
const List<int> _runBpm = [
  99,
  108,
  118,
  127,
  135,
  143,
  149,
  153,
  147,
  151,
  146,
  150,
  145,
  149,
  144,
  148,
  143,
  147,
  141,
  145,
];

List<HeartRateSample> _samples() => [
  for (var i = 0; i < _runBpm.length; i++)
    HeartRateSample(
      dayKey: activityDay,
      sampledAt: activityStart.add(Duration(seconds: 127 * i)),
      bpm: _runBpm[i],
    ),
];
