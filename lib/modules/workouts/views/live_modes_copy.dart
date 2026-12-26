import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/modules/workouts/controllers/live_modes_controller.dart';

/// The words the Live · modes screen puts around its numbers.
abstract final class LiveModesCopy {
  static const String separator = ' \u00b7 ';
  static const String percent = '%';

  static const String rec = 'REC';
  static const String pausedChip = 'PAUSED';

  static const String strap = 'Strap';
  static const String strapAway = 'Strap away';
  static const String fillsInLater = 'fills in later';

  static const String heartRate = 'HEART RATE';
  static const String timeCaption = 'TIME';

  static const String avgHr = 'Avg HR';
  static const String kcal = 'kcal';
  static const String peak = 'Peak';
  static const String hard = 'Hard';
  static const String steps = 'Steps';

  static const String strapNotConnected = 'Strap not connected';
  static const String noReadings = 'No readings from your strap';
  static const String recordingGoesOn = 'Recording goes on';
  static const String workoutPaused = 'Workout paused';
  static const String retry = 'Retry';
  static const String connecting = 'Connecting\u2026';
  static const String heartRatePaused = 'HEART RATE PAUSED';
  static const String missedMinutes = 'Missed minutes sync from strap';

  static const String empty = '\u2014';

  /// `Min 138 · Max 151`.
  static String minMax(int low, int high) => 'Min $low${separator}Max $high';

  /// The strap line under the sport name.
  static String status(LiveModesController controller) {
    if (controller.strapAway && !controller.readingsStopped) return strapAway;
    final battery = controller.batteryPercent.value;
    return battery == null ? strap : '$strap $battery$percent';
  }

  static String clock(int? seconds) =>
      seconds == null ? empty : formatClockDuration(seconds);

  static String count(int? value) => value == null ? empty : '$value';

  /// `AVG 148 BPM`.
  static String average(int? value) => 'AVG ${count(value)} BPM';

  /// `164 · Z4`, or the bare number when no zone is known.
  static String zoneChip(int bpm, int? zone) =>
      zone == null ? '$bpm' : '$bpm${separator}Z$zone';

  static String stepsCount(int? value) {
    if (value == null) return empty;
    final text = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      if (i > 0 && (text.length - i) % 3 == 0) buffer.write(',');
      buffer.write(text[i]);
    }
    return buffer.toString();
  }
}
