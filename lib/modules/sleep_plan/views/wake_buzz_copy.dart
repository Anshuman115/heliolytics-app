/// The words the Wake buzz page draws.
abstract final class WakeBuzzCopy {
  static const String title = 'Wake buzz';
  static const String offWord = 'Off';
  static const String offSub = 'Strap buzzes at wake time';
  static const String offPill = 'wake buzz';
  static const String onSub = 'Tap the strap to stop it';
  static const String strapLostPill = 'not on strap';

  static const String switchTitle = 'Wake buzz';

  static const String smartWake = 'Smart wake';
  static const String smartWakeSub = 'For this alarm';
  static const String smartUnsupported = 'Not supported on this strap';

  static const String alarmCaption = 'ALARM';

  static const String repeatCaption = 'REPEAT';
  static const String noDays = 'No days';
  static const String weekdays = 'Weekdays';
  static const String everyDay = 'Every day';

  static const String strapLostTitle = 'Strap not found';
  static const String strapLostLine = "Alarm isn't on the strap.";
  static const String find = 'Find';

  static const String reading = 'Reading\u2026';
  static const String notRead = 'Not read yet';
  static const String notReadLine = "The strap didn't answer.";
  static const String noAlarmsPill = 'no alarms';
  static const String noAlarmsLine = 'No alarms on the strap.';
  static const String addAlarm = 'Add alarm';

  static const String retry = 'Retry';
  static const String writeFailed = "Couldn't set the alarm";
  static const String writeFailedLine = "The strap didn't take it.";
  static const String retryOnStrap = 'Retry on strap';

  static const String missing = '\u2014';

  /// The day circles, Monday first.
  static const List<String> dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  /// The repeat label for [days], Monday first: no days, every day, the five
  /// weekdays or a count.
  static String daysLabel(List<bool> days) {
    final count = days.where((day) => day).length;
    if (count == 0) return noDays;
    if (count == days.length) return everyDay;
    if (count == 5 && !days[5] && !days[6]) return weekdays;
    return '$count days';
  }
}
