import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/workout_suggestion.dart';

/// The four ways the Edit workout route opens.
enum EditWorkoutMode {
  /// Trim a recorded workout's start and end.
  trim,

  /// Add a workout to a day from its heart-rate span.
  add,

  /// Keep or dismiss a suggested workout.
  suggested,

  /// Confirm deleting a recorded workout.
  delete,
}

/// What the Edit workout route opens with, carried as its route argument.
class EditWorkoutRequest {
  const EditWorkoutRequest({
    required this.mode,
    this.activityId,
    this.dayKey,
    this.start,
    this.end,
    this.recordedStart,
    this.recordedEnd,
    this.maxHr,
    this.sportId,
    this.suggestion,
    this.samples = const <HeartRateSample>[],
  });

  /// Trim over a recorded workout's served times.
  factory EditWorkoutRequest.trim({
    required String id,
    required String dayKey,
    required DateTime start,
    required DateTime end,
    DateTime? recordedStart,
    DateTime? recordedEnd,
    int? maxHr,
    List<HeartRateSample> samples = const <HeartRateSample>[],
  }) => EditWorkoutRequest(
    mode: EditWorkoutMode.trim,
    activityId: id,
    dayKey: dayKey,
    start: start,
    end: end,
    recordedStart: recordedStart,
    recordedEnd: recordedEnd,
    maxHr: maxHr,
    samples: samples,
  );

  /// Delete confirm over a recorded workout.
  factory EditWorkoutRequest.delete({
    required String id,
    required String dayKey,
  }) => EditWorkoutRequest(
    mode: EditWorkoutMode.delete,
    activityId: id,
    dayKey: dayKey,
  );

  /// Add a workout to [dayKey], with an optional sport and draft times.
  factory EditWorkoutRequest.add({
    required String dayKey,
    String? sportId,
    DateTime? start,
    DateTime? end,
    List<HeartRateSample> samples = const <HeartRateSample>[],
  }) => EditWorkoutRequest(
    mode: EditWorkoutMode.add,
    dayKey: dayKey,
    sportId: sportId,
    start: start,
    end: end,
    samples: samples,
  );

  /// Keep or dismiss one suggested workout on its day.
  factory EditWorkoutRequest.suggested({
    required WorkoutSuggestion suggestion,
    String? dayKey,
    int? maxHr,
    List<HeartRateSample> samples = const <HeartRateSample>[],
  }) => EditWorkoutRequest(
    mode: EditWorkoutMode.suggested,
    dayKey: dayKey,
    suggestion: suggestion,
    maxHr: maxHr,
    samples: samples,
  );

  final EditWorkoutMode mode;

  /// The served activity id for trim and delete.
  final String? activityId;

  /// The IST calendar day the workout belongs to.
  final String? dayKey;

  /// Trim: the draft times (the served ones unless the workout was edited
  /// before). Add: the initial span. Suggested: unused.
  final DateTime? start;
  final DateTime? end;

  /// Trim: the raw recorded span (`rawStart`/`rawEnd` from the detail) when
  /// they differ from the served draft; null keeps the recorded span equal to
  /// [start] and [end].
  final DateTime? recordedStart;
  final DateTime? recordedEnd;

  /// The workout's maximum heart rate, for the scrub readout's zone.
  final int? maxHr;

  /// Add: the phone sport id. Suggested: unused (the suggestion carries it).
  final String? sportId;

  /// The suggestion the suggested sheet shows.
  final WorkoutSuggestion? suggestion;

  /// Heart rate samples already loaded by the caller; the controller reads
  /// the day's series itself when this is empty.
  final List<HeartRateSample> samples;
}
