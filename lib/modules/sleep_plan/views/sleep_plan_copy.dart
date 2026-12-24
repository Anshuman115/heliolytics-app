/// The words the Sleep plan screen puts around its numbers.
abstract final class SleepPlanCopy {
  static const String title = 'Sleep plan';
  static const String noPlan = 'No plan';
  static const String pickWake = 'Pick a wake time';
  static const String notSetChip = 'not set';
  static const String fromYourAge = 'FROM YOUR AGE';
  static const String need = 'Need';
  static const String goal = 'goal';
  static const String wake = 'Wake';
  static const String lightsOut = 'Lights out';
  static const String thisWeek = 'This week';
  static const String wakeTimes = 'WAKE TIMES';
  static const String weekdays = 'Weekdays';
  static const String weekend = 'Weekend';
  static const String everyDay = 'Every day';
  static const String lastSevenNights = 'LAST 7 NIGHTS';
  static const String wakeBuzz = 'Wake buzz';
  static const String windDown = 'Wind-down';
  static const String on = 'On';
  static const String off = 'Off';
  static const String wakeTime = 'WAKE TIME';
  static const String sleepNeed = 'SLEEP NEED';
  static const String cancel = 'Cancel';
  static const String save = 'Save';
  static const String saving = 'Saving';
  static const String fromYourAgeChip = 'From your age';
  static const String useAgeDefault = 'Use age default';
  static const String learningYourNeed = 'Learning your need';
  static const String nightsWorn = 'NIGHTS WORN';
  static const String estimatedPlan = 'ESTIMATED PLAN';
  static const String defaultChip = 'default';
  static const String editPlan = 'Edit plan';
  static const String setAPlan = 'Set a plan';
  static const String offline = 'Offline';
  static const String savedPlanLine = 'Saved plan. Edits wait.';
  static const String retry = 'Retry';
  static const String saveFailedTitle = "Couldn't save plan";
  static const String saveFailedSub = "Cloud didn't answer";
  static const String notSavedPill = 'not saved';
  static const String couldNotLoad = 'Could not load';
  static const String planDidNotArrive = "Sleep plan didn't arrive.";
  static const String missing = '\u2014';
  static const List<String> dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  static const List<int> needStepsMin = [420, 480, 540];

  static String tonightWake(String wake) => 'Tonight \u00b7 wake $wake';

  static String windDownLine(String time, {required bool on}) =>
      '$time \u00b7 ${on ? SleepPlanCopy.on : SleepPlanCopy.off}';

  static String planSaved(String wake) => 'Plan saved \u00b7 wake $wake';

  static String goalSaved(int minutes) =>
      'Sleep goal saved \u00b7 ${hoursMinutes(minutes)}';

  static String ofNights(int of) => 'of $of nights';

  static String nightsWornValue(int worn, int of) => '$worn/$of';

  static String planUses(String need) => 'Plan uses $need for now.';

  /// What the lights out time is counted from, the goal or the need.
  static String targetChip(String time, {required bool goal}) =>
      '$time ${goal ? SleepPlanCopy.goal : 'need'}';

  static String hoursMinutes(int minutes) =>
      '${minutes ~/ 60}h ${(minutes % 60).toString().padLeft(2, '0')}m';

  static String hours(int value) => '${value}h';

  static String minutes(int value) => '$value min';

  static String nightsOnPlan(int on, int total) => '$on of $total';

  static String age(int? years) => years?.toString() ?? missing;
}
