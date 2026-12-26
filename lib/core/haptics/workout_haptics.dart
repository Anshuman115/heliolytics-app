import 'package:heliolytics/core/haptics/app_haptics.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';

/// The recorder's controls for a tap inside the app: each one runs the
/// recorder's own call and vibrates once when that call changed the workout.
/// Notification actions and replacement stops call the recorder directly.
///
/// Pause and resume move the state before they first wait, so it is read right
/// after the call and a later change by something else is not counted.
extension WorkoutRecorderHaptics on WorkoutRecorderService {
  Future<WorkoutRecording?> pauseWithFeedback() {
    final before = session?.state;
    final result = pause();
    if (before == WorkoutSessionState.recording &&
        session?.state == WorkoutSessionState.paused) {
      AppHaptics.action();
    }
    return result;
  }

  Future<WorkoutRecording?> resumeWithFeedback() {
    final before = session?.state;
    final result = resume();
    if (before == WorkoutSessionState.paused &&
        session?.state == WorkoutSessionState.recording) {
      AppHaptics.light();
    }
    return result;
  }

  Future<WorkoutRecording?> stopWithFeedback() => _end(stop);

  Future<WorkoutRecording?> stopAtStillWithFeedback() => _end(stopAtStill);

  Future<WorkoutRecording?> _end(
    Future<WorkoutRecording?> Function() end,
  ) async {
    final before = session?.state;
    final ended = await end();
    if (before != null &&
        before != WorkoutSessionState.finished &&
        ended?.session.state == WorkoutSessionState.finished) {
      AppHaptics.success();
    }
    return ended;
  }
}
