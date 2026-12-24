import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';

/// The words of the Workout detection page.
abstract final class StrapWorkoutDetectionCopy {
  static const String title = 'Workout detection';
  static const String on = 'On';
  static const String off = 'Off';
  static const String notSetHere = 'Not set here';
  static const String detectWorkouts = 'Detect workouts';
  static const String sensitivityCaption = 'SENSITIVITY';
  static const String sensitivityHint =
      'High finds more workouts and may guess wrong. Low finds fewer.';
  static const String notReported =
      'The strap does not report this. Set it once to be sure.';
  static const String writeFailed = 'Could not change the setting.';

  static String state(bool? enabled) => switch (enabled) {
    true => on,
    false => off,
    null => notSetHere,
  };

  static String sensitivity(StrapDetectionSensitivity value) => switch (value) {
    StrapDetectionSensitivity.high => 'High',
    StrapDetectionSensitivity.standard => 'Standard',
    StrapDetectionSensitivity.low => 'Low',
  };
}
