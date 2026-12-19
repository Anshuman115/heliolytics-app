import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/edit_workout_request.dart';
import 'package:heliolytics/app/data/models/hr_zones.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/workout_suggestion.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/modules/edit_workout/controllers/edit_workout_controller.dart';

import '../../../support/hr_zones_support.dart';

mixin EditWorkoutServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockEditWorkoutActivities extends Mock
    with EditWorkoutServiceLifecycle
    implements ActivitiesService {}

class MockEditWorkoutSeries extends Mock
    with EditWorkoutServiceLifecycle
    implements MetricSeriesService {}

class MockEditWorkoutRecorder extends Mock
    with EditWorkoutServiceLifecycle
    implements WorkoutRecorderService {}

const String editWorkoutDayKey = '2026-11-30';
const String editWorkoutId = 'act_01J';
const String editWorkoutSuggestionId = 'sug_01K';

/// 12:47 IST on Monday 30 November 2026, the clock a default add reads.
final DateTime editWorkoutNow = DateTime.utc(2026, 11, 30, 7, 17);

/// OpenPencil's recorded workout: 7:10 to 7:52:18 IST, 42:18.
final DateTime trimRecordedStart = DateTime.utc(2026, 11, 30, 1, 40);
final DateTime trimRecordedEnd = DateTime.utc(2026, 11, 30, 2, 22, 18);

/// OpenPencil 00 and 06–07: the draft kept range 7:12 to 7:50:04, 38:04.
final DateTime trimDraftStart = DateTime.utc(2026, 11, 30, 1, 42);
final DateTime trimDraftEnd = DateTime.utc(2026, 11, 30, 2, 20, 4);

/// OpenPencil 01: start dragged to 7:15, end at 7:50:04, 35:04.
final DateTime trimDraggedStart = DateTime.utc(2026, 11, 30, 1, 45);
final DateTime trimDraggedEnd = trimDraftEnd;

/// OpenPencil 02: 12:40 to 13:14 IST, 34 minutes on the 11:00–15:00 axis.
final DateTime addDraftStart = DateTime.utc(2026, 11, 30, 7, 10);
final DateTime addDraftEnd = DateTime.utc(2026, 11, 30, 7, 44);
final DateTime addAxisStart = DateTime.utc(2026, 11, 30, 5, 30);
final DateTime addAxisEnd = DateTime.utc(2026, 11, 30, 9, 30);

WorkoutSuggestion runningSuggestion() => WorkoutSuggestion(
  id: editWorkoutSuggestionId,
  start: trimRecordedStart,
  end: trimRecordedEnd,
  sportId: 'run',
  sportName: 'Running',
);

/// The trim bar's heart rate across 7:10–7:52 IST, 121 bpm at 7:15.
List<HeartRateSample> trimSamples() {
  final samples = <HeartRateSample>[
    for (var minute = 0; minute <= 42; minute += 2)
      HeartRateSample(
        dayKey: editWorkoutDayKey,
        sampledAt: trimRecordedStart.add(Duration(minutes: minute)),
        bpm: 148,
      ),
    HeartRateSample(
      dayKey: editWorkoutDayKey,
      sampledAt: trimDraggedStart,
      bpm: 121,
    ),
  ];
  samples.sort((a, b) => a.sampledAt.compareTo(b.sampledAt));
  return samples;
}

/// The add draft's heart rate across 12:40–13:14 IST, every sample 142.
List<HeartRateSample> addSamples() => [
  for (var minute = 0; minute <= 34; minute += 2)
    HeartRateSample(
      dayKey: editWorkoutDayKey,
      sampledAt: addDraftStart.add(Duration(minutes: minute)),
      bpm: 142,
    ),
];

/// The suggested workout's heart rate across 7:10–7:52 IST, every sample 148.
List<HeartRateSample> suggestedSamples() => [
  for (var minute = 0; minute <= 42; minute += 2)
    HeartRateSample(
      dayKey: editWorkoutDayKey,
      sampledAt: trimRecordedStart.add(Duration(minutes: minute)),
      bpm: 148,
    ),
];

/// OpenPencil 00–01, 05–07: trim with the recorded raw span and draft range.
EditWorkoutRequest trimRequest({List<HeartRateSample>? samples}) =>
    EditWorkoutRequest.trim(
      id: editWorkoutId,
      dayKey: editWorkoutDayKey,
      start: trimDraftStart,
      end: trimDraftEnd,
      recordedStart: trimRecordedStart,
      recordedEnd: trimRecordedEnd,
      samples: samples ?? trimSamples(),
    );

/// OpenPencil 02: add a 34 minute cycling workout on Monday.
EditWorkoutRequest addRequest({
  String dayKey = editWorkoutDayKey,
  String? sportId = 'outdoor_cycling',
  DateTime? start,
  DateTime? end,
  List<HeartRateSample>? samples,
}) => EditWorkoutRequest.add(
  dayKey: dayKey,
  sportId: sportId,
  start: start ?? addDraftStart,
  end: end ?? addDraftEnd,
  samples: samples ?? addSamples(),
);

/// OpenPencil 03: suggested running workout.
EditWorkoutRequest suggestedRequest() => EditWorkoutRequest.suggested(
  suggestion: runningSuggestion(),
  dayKey: editWorkoutDayKey,
  samples: suggestedSamples(),
);

/// OpenPencil 04: delete confirm.
EditWorkoutRequest deleteRequest() =>
    EditWorkoutRequest.delete(id: editWorkoutId, dayKey: editWorkoutDayKey);

/// Registers the model types mocktail matches with `any()` or `any(named:)`.
void registerEditWorkoutFallbacks() {
  registerFallbackValue(DateTime.utc(2000));
}

/// The services behind one Edit workout controller.
class EditWorkoutFixture {
  EditWorkoutFixture({HrZoneProfile? profile})
    : hrZones = resolvedHrZones(profile ?? testHrZoneProfile);

  final MockEditWorkoutActivities activities = MockEditWorkoutActivities();
  final MockEditWorkoutSeries series = MockEditWorkoutSeries();
  final MockEditWorkoutRecorder recorder = MockEditWorkoutRecorder();
  final MockHrZonesService hrZones;

  /// When set, an edit call waits on it so a test can read the saving state.
  Completer<void>? pendingSave;

  /// Stubs every write with a success, and the series with the trim samples.
  void setUp() {
    when(
      () => activities.updateActivityTimes(
        any(),
        start: any(named: 'start'),
        end: any(named: 'end'),
      ),
    ).thenAnswer((_) async {
      if (pendingSave != null) await pendingSave!.future;
    });
    when(
      () => activities.createActivity(
        dayKey: any(named: 'dayKey'),
        start: any(named: 'start'),
        end: any(named: 'end'),
        sportId: any(named: 'sportId'),
      ),
    ).thenAnswer((_) async {
      if (pendingSave != null) await pendingSave!.future;
    });
    when(() => activities.deleteActivity(any())).thenAnswer((_) async {
      if (pendingSave != null) await pendingSave!.future;
    });
    when(() => activities.restoreActivity(any())).thenAnswer((_) async {});
    when(() => activities.keepActivity(any())).thenAnswer((_) async {
      if (pendingSave != null) await pendingSave!.future;
    });
    when(() => activities.dismissSuggestion(any())).thenAnswer((_) async {
      if (pendingSave != null) await pendingSave!.future;
    });
    when(
      () => series.fetchHeartRateForDay(any()),
    ).thenAnswer((_) async => trimSamples());
    when(() => recorder.discard(any())).thenAnswer((_) async {});
  }

  EditWorkoutController controller(EditWorkoutRequest request) =>
      EditWorkoutController(
        request: request,
        activities: activities,
        series: series,
        hrZones: hrZones,
        recorder: recorder,
        now: () => editWorkoutNow,
      );

  EditWorkoutController put(EditWorkoutRequest request) =>
      Get.put(controller(request));
}
