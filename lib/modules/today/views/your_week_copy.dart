import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/utils/formatters.dart';

/// Every word the Your week row, its week story page and its day by day page
/// draw.
abstract final class YourWeekCopy {
  static const String previousWeek = 'Previous week';
  static const String nextWeek = 'Next week';
  static const String share = 'Share';
  static const String caption = 'YOUR WEEK';
  static const String title = 'Your week';
  static const String stepsADay = 'STEPS A DAY';
  static const String oneDot = '1 dot = 2,000 steps';
  static const String weekInNumbers = 'THE WEEK IN NUMBERS';
  static const String againstLastWeek = 'AGAINST LAST WEEK';
  static const String lastSavedWeek = 'LAST SAVED WEEK';
  static const String activeMin = 'Active min';
  static const String workouts = 'Workouts';
  static const String avgAsleep = 'Avg asleep';
  static const String dayByDay = 'Day by day';
  static const String daysCount = '7 days';
  static const String stepsActiveAsleep = 'Steps · active · asleep';
  static const String nothingRecorded = 'Nothing recorded';
  static const String tonight = 'Tonight';
  static const String asleepCounts = 'Asleep counts the night after.';
  static const String loading = 'loading';
  static const String failedTitle = "Couldn't load your week";
  static const String failedSubtitle = 'Check your connection.';
  static const String retry = 'Retry';
  static const String tooFewDays = 'Too few days to compare';
  static const String noDaysRecorded = 'No days recorded';
  static const String oneMoreWorkout = 'One more workout';
  static const String oneFewerWorkout = 'One fewer workout';
  static const String shareFailed = "Couldn't open the share sheet";

  /// The shared text: the week's dates and the numbers the story page draws.
  /// A number the week does not have is left out.
  static String shareText({
    required String weekStart,
    required String weekEnd,
    required int? stepsADayCount,
    required int activeMin,
    required int workouts,
    required int? asleepMins,
  }) => [
    '$title · ${weekRange(weekStart, weekEnd)}',
    if (stepsADayCount != null) '${stepsValue(stepsADayCount)} steps a day',
    '$activeMin min active',
    '$workouts ${workouts == 1 ? 'workout' : 'workouts'}',
    if (asleepMins != null) 'Avg asleep ${asleep(asleepMins)}',
  ].join('\n');

  /// The day letters of a week, the chosen week start first.
  static List<String> get dayLetters =>
      weekOrdered(const ['M', 'T', 'W', 'T', 'F', 'S', 'S']);

  /// The dash between the two numbers of a week range.
  static const String rangeDash = '–';

  /// The minus sign the drawn percent uses.
  static const String minus = '−';

  /// `23–29 Nov`, or `29 Nov–3 Dec` across a month.
  static String weekRange(
    String weekStart,
    String weekEnd, {
    bool caps = false,
  }) {
    final start = dayKeyToDate(weekStart);
    final end = dayKeyToDate(weekEnd);
    final sameMonth = start.month == end.month;
    final startText = DateFormat(sameMonth ? 'd' : 'd MMM').format(start);
    final endText = DateFormat('d MMM').format(end);
    final text = '$startText$rangeDash$endText';
    return caps ? text.toUpperCase() : text;
  }

  /// `Mon 23`, the day by day row's title.
  static String dayTitle(String dayKey) =>
      DateFormat('EEE d').format(dayKeyToDate(dayKey));

  /// `Saturday`, for the busiest day line.
  static String weekday(String dayKey) =>
      DateFormat('EEEE').format(dayKeyToDate(dayKey));

  /// `11,240 steps · 48 min`.
  static String dayRow(int steps, int activeMin) =>
      '${formatStepCount(steps)} steps · $activeMin min';

  /// `11,330`, the story page's steps a day.
  static String stepsValue(int steps) => formatStepCount(steps);

  /// `9,780 steps a day`, the saved week's average.
  static String savedStepsADay(int steps) =>
      '${formatStepCount(steps)} steps a day';

  /// `+12% steps` or `−28% steps`, the row's compare line.
  static String stepsChange(int pct) =>
      pct >= 0 ? '+$pct% steps' : '$minus${pct.abs()}% steps';

  /// `5 of 7 days at goal`.
  static String daysAtGoal(int days) => '$days of 7 days at goal';

  /// `4 days recorded`, or `1 day recorded`.
  static String daysRecorded(int days) =>
      days == 1 ? '1 day recorded' : '$days days recorded';

  /// `Steps up 12%`.
  static String stepsUp(int pct) => 'Steps up $pct%';

  /// `Steps down 28%`.
  static String stepsDown(int pct) => 'Steps down ${pct.abs()}%';

  /// `2 more workouts` or `2 fewer workouts`.
  static String workoutsChange(int delta) => delta > 0
      ? (delta == 1 ? oneMoreWorkout : '$delta more workouts')
      : (delta == -1 ? oneFewerWorkout : '${delta.abs()} fewer workouts');

  /// `Busiest on Saturday`.
  static String busiest(String dayKey) => 'Busiest on ${weekday(dayKey)}';

  /// `7h 46m`, the night after a day.
  static String asleep(int mins) => formatSleepMins(mins);
}
