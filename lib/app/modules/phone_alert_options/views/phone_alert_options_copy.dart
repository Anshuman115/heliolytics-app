// ignore_for_file: deprecated_member_use

/// The words Phone alert options puts around its choices.
abstract final class PhoneAlertOptionsCopy {
  static const String alertOptions = 'Alert options';
  static const String callBuzz = 'Call buzz';
  static const String buzzPatterns = 'Buzz patterns';

  static const String quietHours = 'Quiet hours';
  static const String from = 'FROM';
  static const String to = 'TO';
  static const String hourScale0 = '0';
  static const String hourScale6 = '6';
  static const String hourScale12 = '12';
  static const String hourScale18 = '18';
  static const String hourScale24 = '24';

  static const String off = 'Off';
  static const String buzzAnyTime = 'buzz any time';
  static const String quiet = 'quiet';
  static const String noQuietTime = 'no quiet time';
  static const String followsDoNotDisturb = 'Follows Do Not Disturb.';
  static const String pickDifferentStartAndEnd =
      'Pick different start and end.';

  static const String callsToo = 'Calls too';
  static const String callsStillBuzz = 'Calls still buzz';
  static const String callsStillBuzzLine = 'Calls still buzz.';
  static const String callsStaySilentToo = 'Calls stay silent too';

  static const String incomingCalls = 'Incoming calls';
  static const String buzzWhileItRings = 'Buzz while it rings';
  static const String perCall = 'per call';
  static const String thenItStops = 'Then it stops.';
  static const String style = 'STYLE';
  static const String steady = 'Steady';
  static const String pulsed = 'Pulsed';
  static const String buzzLength = 'BUZZ LENGTH';
  static const String fiveSeconds = '5 s';
  static const String tenSeconds = '10 s';
  static const String fifteenSeconds = '15 s';
  static const String untilAnswered = 'Until answered';
  static const String untilAnsweredHero = 'until asked';

  static const String appBuzz = 'app buzz';
  static const String presets = 'PRESETS';
  static const String pickOne = 'Pick one';
  static const String single = 'Single';
  static const String doubleBuzz = 'Double';
  static const String triple = 'Triple';
  static const String longBuzz = 'Long';
  static const String customPattern = 'Custom pattern';

  static const String save = 'Save';
  static const String saveOnPhone = 'Save on phone';
  static const String retrySave = 'Retry save';
  static const String testNow = 'Test now';

  static const String savedToast = 'Quiet hours saved';
  static const String couldNotSaveToast = "Couldn't save";
  static const String buzzDidNotPlayToast = "Couldn't buzz";

  static const String couldNotLoad = 'Could not load';
  static const String optionsDidNotArrive =
      "Phone alert options didn't arrive.";
  static const String retry = 'Retry';
  static const String loadingOptions = 'Loading your options\u2026';

  static const String phoneAccessBlocked = 'Phone access blocked';
  static const String androidWontAskAgain = "Android won't ask again.";
  static const String openSettings = 'Open settings';

  static const String offlineTitle = "You're offline";
  static const String offlineLine = "Saves when you're back.";

  /// `8h 30m`, the quiet length above the quiet card.
  static String quietLength(int minutes) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return '${hours}h ${rest.toString().padLeft(2, '0')}m';
  }

  /// `22:30\u201307:00`, the window beside the quiet chip.
  static String windowLabel(String from, String to) => '$from\u2013$to';

  /// `Calls silent 22:30\u201307:00.`, the line under the calls card.
  static String callsSilentLine(String from, String to) =>
      'Calls silent ${windowLabel(from, to)}.';

  /// The hero word for a call buzz length.
  static String callBuzzHero(String wireName) => switch (wireName) {
    '5s' => fiveSeconds,
    '10s' => tenSeconds,
    '15s' => fifteenSeconds,
    _ => untilAnsweredHero,
  };

  /// The hero word for an app buzz preset.
  static String presetHero(String wireName) => switch (wireName) {
    'single' => single,
    'double' => doubleBuzz,
    'triple' => triple,
    'long' => longBuzz,
    _ => customPattern,
  };

  /// What a preset feels like, under the hero word.
  static String presetLine(String wireName) => switch (wireName) {
    'single' => 'One short buzz.',
    'double' => 'Two short buzzes.',
    'triple' => 'Three short buzzes.',
    'long' => 'One long buzz.',
    _ => 'Your own pattern.',
  };

  /// `300 / 600`, the custom steps beside the custom row.
  static String customSteps(int onMs, int offMs) => '$onMs / $offMs';
}
