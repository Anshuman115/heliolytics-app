/// The words the Wind-down reminder screen puts around its numbers.
abstract final class WindDownCopy {
  static const String title = 'Wind-down';
  static const String offWord = 'Off';
  static const String offSub = 'A nudge before lights out';
  static const String offPill = 'wind-down';
  static const String switchTitle = 'Wind-down reminder';
  static const String switchOffSub = 'Before lights out';
  static const String phone = 'Phone';
  static const String strap = 'Strap';
  static const String pattern = 'Pattern';
  static const String blocked = 'blocked';
  static const String noStrap = 'no strap';
  static const String notificationsOff = 'Notifications off';
  static const String notificationsLine = "Phone can't remind you.";
  static const String allow = 'Allow';
  static const String strapOffline = 'Strap offline';
  static const String strapLine = 'Phone reminder only.';
  static const String connect = 'Connect';
  static const String beforeBed = 'BEFORE BED';
  static const String reminder = 'reminder';
  static const String lightsOut = 'lights out';
  static const String wake = 'wake';
  static const String sheetCaption = 'STRAP PATTERN';
  static const String test = 'Test';
  static const String save = 'Save';
  static const String testing = 'Testing';
  static const String testFailed = 'Failed. Retry';
  static const String saving = 'Saving';
  static const String leadNotSaved = "Couldn't save lead time";
  static const String planNotLoaded = "Couldn't load your plan";
  static const String tryAgain = 'Try again.';
  static const String retry = 'Retry';
  static const String needWake = 'set a wake time first';
  static const String noteOff = '45 min to unwind';
  static const String noteBlocked = 'strap buzz still works';
  static const String noteDisconnected = 'strap buzz waits';
  static const String missing = '\u2014';
  static String onSub(String buzz) => 'Phone and strap buzz at $buzz';

  static String strapOnlySub(String buzz) => 'Strap buzz at $buzz';

  static String phoneOnlySub(String buzz) => 'Phone buzz at $buzz';

  static String tonightAt(String buzz) => 'Tonight at $buzz';

  static String lightsOutLine(String bed) => 'lights out $bed';

  static String leadLabel(int minutes) => '$minutes min';

  static String saved(String buzz) => 'Reminder on \u00b7 $buzz';
}
