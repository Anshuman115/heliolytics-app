/// The words the Sleep goal sheet puts around its numbers.
abstract final class SleepGoalCopy {
  static const String goalTitle = 'SLEEP GOAL';
  static const String needTitle = 'SLEEP NEED';
  static const String fromYourAge = 'From your age';
  static const String goalRing = 'Goal ring and goal met use it.';
  static const String cancel = 'Cancel';
  static const String save = 'Save';
  static const String retry = 'Retry';
  static const String couldNotSave = "Couldn't save goal";
  static const String noCloud = 'No cloud. Try again.';
  static const String profile = 'Profile';
  static const String age = 'Age';
  static const String defaultSource = 'Default';
  static const String notSet = 'Not set';
  static const String untilYouAddAge = 'Until you add age';
  static const String setNeedInProfile = 'Set need in Profile to override.';
  static const String pickMyOwn = 'Pick my own';
  static const String missing = '\u2014';
  static const String offlineTitle = "You're offline";
  static const String offlineSub = 'Showing saved copy';
  static const String notLoaded = 'Not loaded';
  static const String loadFailed = 'Sleep goal didn\u2019t load.';
  static const String tryAgain = 'Try again';

  static String overNeed(int minutes) => '+${minutes}m over need';

  static String need(String value) => 'Need $value';

  static String useAsGoal(String value) => 'Use $value as goal';

  /// The age row: `34 years` and the guideline range, `7–9 h`.
  static String ageLine(int years, int? rangeMin, int? rangeMax) {
    final age = '$years years';
    if (rangeMin == null || rangeMax == null) return age;
    return '$age \u00b7 ${rangeMin ~/ 60}\u2013${rangeMax ~/ 60} h';
  }
}
