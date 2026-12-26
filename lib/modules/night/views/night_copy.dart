/// The words the Night screen puts around its numbers.
abstract final class NightCopy {
  static const String adjustSleep = 'Adjust sleep';
  static const String deleteSleep = 'Delete sleep';
  static const String title = 'Night';
  static const String caption = 'SLEEP';
  static const String slept = 'SLEPT';
  static const String plan = 'Plan';
  static const String vsPrior = 'vs prior 30 days';
  static const String percent = '%';

  static const String cycle = 'SLEEP CYCLE';
  static const String stages = 'STAGES';
  static const String deep = 'Deep';
  static const String rem = 'REM';
  static const String light = 'Light';
  static const String awake = 'Awake';

  static const String inBed = 'In bed';
  static const String wakes = 'Wakes';
  static const String naps = 'Naps';
  static const String none = 'None';

  static const String stress = 'SLEEP STRESS';
  static const String duringSleep = 'During sleep';
  static const String low = 'Low';
  static const String medium = 'Medium';
  static const String high = 'High';

  static const String vitals = 'Vitals';
  static const String breathing = 'Breathing';
  static const String regularity = 'Regularity';
  static const String whatShapedIt = 'What shaped it';
  static const String morning = 'Morning';

  static const String napHead = 'NAPS';

  static const String noSleep = 'No sleep';
  static const String notYet = 'Not yet';
  static const String showsAfterWake = 'Shows after you wake.';
  static const String noNightSleep = 'No night sleep recorded';
  static const String noRecord = 'No sleep recorded this night.';
  static const String unavailable = 'Night unavailable';
  static const String couldNotLoad = "Couldn't load this night";
  static const String retry = 'Retry';
  static const String nothingToShow = 'Nothing to show.';
  static const String errorNote = 'check your connection';

  static const String dash = '\u2014';
  static const String dashPair = '\u2013 \u2013';
  static const String sleepDeleted = 'Sleep deleted';
  static const String deletedSleep = 'Deleted sleep';
  static const String backFor7Days = 'back for 7 days';
  static const String minus = '\u2212';

  /// `7h 46m`, with the minutes always two digits; `25m` under an hour.
  static String duration(int? mins) {
    if (mins == null) return dash;
    if (mins < 60) return '${mins}m';
    final rest = (mins % 60).toString().padLeft(2, '0');
    return '${mins ~/ 60}h ${rest}m';
  }

  /// `+9`, `−21`; `+0` for no change.
  static String delta(int value) {
    if (value == 0) return '+0';
    return value > 0 ? '+$value' : '$minus${value.abs()}';
  }

  static String efficiency(int? value) =>
      value == null ? dash : '$value$percent efficient';

  /// What a screen reader says for a figure the night does not have.
  static const String notRecorded = 'Not recorded';

  /// `In bed, 7h 46m`, a name and its figure read together.
  static String spoken(String name, String value) => '$name, $value';

  /// `Sleep score 86`, the big number read aloud.
  static String scoreSpoken(int? score) =>
      'Sleep score ${score ?? 'not available'}';

  /// `Sleep cycle, 22:58 to 06:44`, the timeline read aloud.
  static String cycleSpoken(String from, String to) =>
      'Sleep cycle, $from to $to';

  static const String stagesIncomplete = 'Stages incomplete';
  static const String noStages = 'No stages recorded';

  /// `Stages recorded until 04:50`, where a cut timeline stops.
  static String stagesUntil(String time) => 'Stages recorded until $time';

  /// `16:59 – 20:11`, both in the clock the user chose.
  static String napTimes(String from, String to) => '$from \u2013 $to';

  /// `Light 1h 20m · Deep 40m`, the stages the nap has, with a word when they
  /// were cut short or never came.
  static String napStages({
    required int light,
    required int deep,
    required int rem,
    required int awake,
    required bool cut,
  }) {
    final parts = [
      if (light > 0) 'Light ${duration(light)}',
      if (deep > 0) 'Deep ${duration(deep)}',
      if (rem > 0) 'REM ${duration(rem)}',
      if (awake > 0) 'Awake ${duration(awake)}',
    ];
    if (parts.isEmpty) return noStages;
    if (cut) parts.add(stagesIncomplete);
    return parts.join(' \u00b7 ');
  }

  static String count(int value) => value.toString();
}
