import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/utils/display_format.dart';

/// The words the Today check-in card puts around its numbers.
abstract final class TodayCheckInCopy {
  static const String checkInCaption = 'HOW DO YOU FEEL?';
  static const String youFeltCaption = 'YOU FELT';
  static const String notScored = 'Not scored';
  static const String savedPrefix = 'Saved';
  static const String edit = 'Edit';
  static const String cancel = 'Cancel';
  static const String save = 'Save';
  static const String notSaved = 'Not saved';
  static const String loadFailed = "Couldn't load check-in";
  static const String retry = 'Retry';
  static const String saving = 'Saving…';
  static const String sendsWhenOnline = 'Sends when online';

  /// `1 Poor` to `5 Great`.
  static const List<(int, String)> scale = [
    (1, 'Poor'),
    (2, 'Low'),
    (3, 'OK'),
    (4, 'Good'),
    (5, 'Great'),
  ];

  static String scaleLabel(int score) =>
      scale.firstWhere((entry) => entry.$1 == score).$2;

  /// `06:55` on the IST wall clock.
  static String clock(DateTime instant) =>
      formatWallClock(istWallClock(instant));
}
