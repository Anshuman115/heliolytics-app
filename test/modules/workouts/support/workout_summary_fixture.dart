import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/utils/workout_hr_stats.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/activity_detail.dart';
import 'package:heliolytics/data/models/activity_route.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/hr_detail.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/models/recovery_time.dart';
import 'package:heliolytics/data/models/recovery_time_summary.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/workouts/workout_session_service.dart';
import 'package:heliolytics/modules/workouts/controllers/workout_summary_controller.dart';

import '../../../support/hr_zones_support.dart';

/// Opens the summary's More menu, which holds one entry named [action].
Future<void> openMoreMenu(WidgetTester tester, String action) async {
  expect(find.text(action), findsNothing);
  await tester.tap(find.byIcon(TdIcons.ellipsis));
  await tester.pumpAndSettle();
  expect(find.text(action), findsOneWidget);
}

/// Picks [action] from the summary's More menu.
Future<void> pickFromMoreMenu(WidgetTester tester, String action) async {
  await openMoreMenu(tester, action);
  await tester.tap(find.text(action));
  await tester.pumpAndSettle();
}

mixin WorkoutSummaryServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockWorkoutSummaryActivities extends Mock
    with WorkoutSummaryServiceLifecycle
    implements ActivitiesService {
  MockWorkoutSummaryActivities() {
    when(() => changes).thenAnswer((_) => const Stream<String>.empty());
  }
}

class MockWorkoutSummaryNotes extends Mock
    with WorkoutSummaryServiceLifecycle
    implements NotesService {}

class MockWorkoutSummarySeries extends Mock
    with WorkoutSummaryServiceLifecycle
    implements MetricSeriesService {}

class MockWorkoutSummaryRecovery extends Mock
    with WorkoutSummaryServiceLifecycle
    implements RecoveryTimeSummaryService {}

/// Readings five seconds apart that fall from [high] to [low] around [end].
List<HrPoint> dropPoints(DateTime end, {int high = 152, int low = 128}) => [
  for (var second = -60; second <= 60; second += 5)
    HrPoint(
      sampledAt: end.add(Duration(seconds: second)),
      bpm: high - ((second + 60) * (high - low) / 120).round(),
    ),
];

class MockWorkoutSummaryUploader extends Mock
    implements WorkoutSessionService {}

WorkoutSession _summaryFallbackSession() => WorkoutSession(
  sportId: 'run',
  state: WorkoutSessionState.finished,
  startedAt: DateTime.utc(2026, 1, 1),
);

/// Fixed clock: 2026-12-11 06:00 UTC (11:30 IST).
DateTime workoutSummaryNow() => DateTime.utc(2026, 12, 11, 6);

const String workoutSummaryDayKey = '2026-12-06';
const String workoutSummaryId = 'act_01J';

ActivityDetail workoutSummaryDetail({
  String id = workoutSummaryId,
  int sportType = 1,
  String sportName = 'Outdoor Running',
  String? sportId,
  int? avgHr = 148,
  int? maxHr = 176,
  int? minHr = 98,
  int durationSec = 2538,
  int? distanceM = 6000,
  int? calories = 412,
  bool? caloriesEstimated,
  double? trainingLoad = 8.6,
  double? loadUsual = 7.4,
  int? recoveryHours = 22,
  double? trainingEffect = 3.4,
  int? hrDropBpm = 24,
  ActivityCompare? compareToLast = const ActivityCompare(
    id: 'act_00Z',
    distanceM: 5000,
    paceDeltaSec: -8,
  ),
  List<ActivityZone> zones = const [
    ActivityZone(zone: 1, sec: 200),
    ActivityZone(zone: 5, sec: 180),
  ],
  List<ActivitySplit>? splits = const [
    ActivitySplit(km: 1, sec: 440),
    ActivitySplit(km: 2, sec: 432),
  ],
  int? steps = 6120,
  DateTime? startedAt,
  DateTime? endedAt,
}) {
  final start = startedAt ?? DateTime.utc(2026, 12, 6, 1, 40);
  final end = endedAt ?? start.add(Duration(seconds: durationSec));
  return ActivityDetail(
    id: id,
    kind: ActivityKind.workout,
    dayKey: workoutSummaryDayKey,
    startedAt: start,
    endedAt: end,
    durationSec: durationSec,
    sportType: sportType,
    sportName: sportName,
    sportId: sportId,
    hasDetail: true,
    distanceM: distanceM,
    calories: calories,
    caloriesEstimated: caloriesEstimated,
    avgHr: avgHr,
    maxHr: maxHr,
    minHr: minHr,
    trainingLoad: trainingLoad,
    loadUsual: loadUsual,
    trainingEffect: trainingEffect,
    recoveryHours: recoveryHours,
    hrDropBpm: hrDropBpm,
    compareToLast: compareToLast,
    steps: steps,
    zones: zones,
    splits: splits,
  );
}

List<HeartRateSample> mindSamples() {
  final start = DateTime.utc(2026, 12, 6, 1, 40);
  return [
    HeartRateSample(
      dayKey: workoutSummaryDayKey,
      sampledAt: start.subtract(const Duration(minutes: 1)),
      bpm: 90,
    ),
    HeartRateSample(dayKey: workoutSummaryDayKey, sampledAt: start, bpm: 78),
    HeartRateSample(
      dayKey: workoutSummaryDayKey,
      sampledAt: start.add(const Duration(minutes: 7)),
      bpm: 59,
    ),
    HeartRateSample(
      dayKey: workoutSummaryDayKey,
      sampledAt: start.add(const Duration(minutes: 15)),
      bpm: 62,
    ),
    HeartRateSample(
      dayKey: workoutSummaryDayKey,
      sampledAt: start.add(const Duration(minutes: 16)),
      bpm: 95,
    ),
  ];
}

RecoveryTimeSummary recoverySummaryFor(
  String dayKey, {
  int hoursLeft = 18,
  int? windowHours = 22,
}) => RecoveryTimeSummary(
  dayKey: dayKey,
  recovery: RecoveryTime(
    dayKey: dayKey,
    hoursLeft: hoursLeft,
    readyAt: DateTime.utc(2026, 12, 7, 0, 22),
    workoutId: workoutSummaryId,
    windowHours: windowHours,
  ),
);

/// The finished run the 10 not-saved frame draws, as the phone holds it.
WorkoutRecording workoutSummaryLocalRecording() {
  final start = DateTime.utc(2026, 12, 11, 1, 40); // 07:10 IST.
  const splitSecs = [440, 432, 425, 418, 412, 406];
  const splitHr = [140, 140, 140, 155, 155, 176];
  final points = <WorkoutTrackPoint>[
    WorkoutTrackPoint(
      at: start,
      lat: 12.9710,
      lng: 77.5940,
      accM: 4,
      hr: 140,
      distanceM: 0,
    ),
  ];
  var elapsed = 0;
  var distance = 0;
  for (var index = 0; index < splitSecs.length; index++) {
    elapsed += splitSecs[index];
    distance += 1000;
    points.add(
      WorkoutTrackPoint(
        at: start.add(Duration(seconds: elapsed)),
        lat: 12.9710 + index * 0.005,
        lng: 77.5940 + index * 0.005,
        accM: 4,
        hr: splitHr[index],
        distanceM: distance,
      ),
    );
  }
  final session = WorkoutSession(
    sportId: 'run',
    sportFamily: WorkoutSportFamily.distance,
    state: WorkoutSessionState.finished,
    startedAt: start,
    endedAt: start.add(const Duration(seconds: 2538)),
    distanceM: 6000,
    paceSecPerKm: 423,
    elapsedSec: 2538,
    steps: 6120,
    gps: points,
    hrSamples: [
      WorkoutHrSample(at: start.add(const Duration(seconds: 60)), hr: 140),
    ],
  );
  return WorkoutRecording(
    session: session,
    zones: testHrZoneProfile,
    body: const WorkoutBody(weightKg: 70, ageYears: 30, male: true),
    gpsAccuracyM: 4,
    findingGps: false,
    autoPauseAfter: const Duration(minutes: 8),
    stillSince: start.add(const Duration(seconds: 2538)),
    estimateDistanceM: 6000,
    estimatePaceSecPerKm: 423,
    avgPaceSecPerKm: 423,
    avgBpm: 148,
    kcal: 412,
    peakBpm: 176,
    zoneMinutes: const [3, 9, 16, 10, 3],
    zoneSeconds: const [185, 545, 965, 605, 185],
  );
}

/// The services behind one Workout summary controller.
class WorkoutSummaryHarness {
  WorkoutSummaryHarness({
    ActivityDetail? detail,
    Map<String, String>? notes,
    List<HeartRateSample>? samples,
    this.detailFail = false,
    this.notesFail = false,
    this.seriesFail = false,
    this.recoveryFail = false,
    this.servedWindow,
    ConnectivityState? connectivity,
    this.detailGate,
    this.localClientId,
    WorkoutRecording? recording,
    bool notSaved = true,
    this.uploadFails = false,
    this.servedId = workoutSummaryId,
    DateTime? syncedAt,
    this.dropTrace,
    this.dropFail = false,
  }) : detail = detail ?? workoutSummaryDetail(),
       syncedAt = Rxn<DateTime>(syncedAt),
       notes = notes ?? const {},
       samples = samples ?? const [],
       connectivity = connectivity ?? ConnectivityState() {
    if (localClientId != null) {
      registerFallbackValue(_summaryFallbackSession());
      when(() => uploader.upsert(any(), any())).thenAnswer((invocation) async {
        if (uploadFails) throw StateError('upload unavailable');
        final session = invocation.positionalArguments[1] as WorkoutSession;
        return session.copyWith(id: servedId);
      });
      final recorder = WorkoutRecorderService(
        uploader: uploader,
        hrZones: resolvedHrZones(),
        now: workoutSummaryNow,
      );
      recorder.recording.value = recording ?? workoutSummaryLocalRecording();
      recorder.notSaved.value = notSaved;
      this.recorder = recorder;
    }
    when(() => readActivities.fetchDetail(any())).thenAnswer((_) async {
      final gate = detailGate;
      if (gate != null) return gate.future;
      if (detailFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/activities/act_01J',
        );
      }
      return this.detail;
    });
    when(() => readActivities.fetchRoute(any())).thenAnswer((_) async => route);
    when(() => readActivities.deleteActivity(any())).thenAnswer((_) async {});
    when(() => readActivities.restoreActivity(any())).thenAnswer((_) async {});
    when(() => readActivities.markChanged(any())).thenAnswer((_) {});
    when(() => readNotes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return DayNotes(dayKey: workoutSummaryDayKey, notes: this.notes);
    });
    when(() => readSeries.fetchHeartRateForDay(any())).thenAnswer((_) async {
      if (seriesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/metrics/hr',
        );
      }
      return this.samples;
    });
    when(
      () => readSeries.fetchHrDetail(
        any(),
        detailFrom: any(named: 'detailFrom'),
        detailTo: any(named: 'detailTo'),
      ),
    ).thenAnswer((invocation) async {
      if (dropFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/metrics/hr',
        );
      }
      final from = invocation.namedArguments[#detailFrom] as DateTime;
      final to = invocation.namedArguments[#detailTo] as DateTime;
      return HrDetail(
        secondBySecond: HrSecondBySecond(
          from: from,
          to: to,
          points: dropTrace ?? dropPoints(this.detail.endedAt),
        ),
      );
    });
    when(() => readRecovery.fetchDay(any())).thenAnswer((_) async {
      if (recoveryFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/recovery-time',
        );
      }
      return recoverySummaryFor(
        workoutSummaryDayKey,
        windowHours: servedWindow ?? this.detail.recoveryHours,
      );
    });
  }

  ActivityDetail detail;
  final Map<String, String> notes;
  final List<HeartRateSample> samples;
  bool detailFail;

  /// The route the server holds; null answers like a workout without GPS.
  ActivityRoute? route;
  bool notesFail;
  bool seriesFail;
  bool recoveryFail;

  /// When the strap last synced.
  final Rxn<DateTime> syncedAt;

  /// The readings around the end; null serves [dropPoints].
  final List<HrPoint>? dropTrace;
  final bool dropFail;

  /// The window the recovery route serves; defaults to the detail's hours.
  final int? servedWindow;
  final ConnectivityState connectivity;
  Completer<ActivityDetail>? detailGate;

  /// The client id the page was opened for when it shows the phone's copy;
  /// null for a served activity.
  final String? localClientId;

  /// True when the recorder's retry upload should fail.
  bool uploadFails;

  /// The server id the upload returns when it succeeds.
  final String servedId;

  final readActivities = MockWorkoutSummaryActivities();
  final readNotes = MockWorkoutSummaryNotes();
  final readSeries = MockWorkoutSummarySeries();
  final readRecovery = MockWorkoutSummaryRecovery();
  final uploader = MockWorkoutSummaryUploader();
  WorkoutRecorderService? recorder;

  /// A harness whose summary shows the phone's copy of [recording].
  static WorkoutSummaryHarness local({
    WorkoutRecording? recording,
    bool notSaved = true,
    Map<String, String>? notes,
    bool uploadFails = false,
    String servedId = workoutSummaryId,
    ActivityDetail? detail,
  }) {
    final local = recording ?? workoutSummaryLocalRecording();
    return WorkoutSummaryHarness(
      localClientId: local.clientId,
      recording: local,
      notSaved: notSaved,
      notes: notes,
      uploadFails: uploadFails,
      servedId: servedId,
      detail: detail,
    );
  }

  WorkoutSummaryController controller({String id = workoutSummaryId}) =>
      WorkoutSummaryController(
        id: localClientId == null ? id : '',
        localClientId: localClientId,
        recorder: recorder,
        activities: readActivities,
        notes: readNotes,
        series: readSeries,
        recovery: readRecovery,
        connectivity: connectivity,
        hrZones: resolvedHrZones(),
        syncedAt: syncedAt,
        now: workoutSummaryNow,
      );
}
