// ignore_for_file: deprecated_member_use

/// The words the Off-body reminder page puts around its numbers.
abstract final class StrapOffBodyCopy {
  static const String connecting = 'Connecting…';
  static const String retry = 'Try again';
  static const String busyTitle = 'Strap is busy';
  static const String busySub = 'Read the switch again in a moment.';
  static const String failedCaption = 'OFF-BODY';
  static const String failedTitle = 'Not loaded';
  static const String failedMessage = "The reminder didn't load.";
  static const String title = 'Off-body reminder';
  static const String howItWorks = 'HOW IT HAPPENS';
  static const String stepWatch = 'Strap leaves wrist';
  static const String stepBuzz = 'Strap buzzes once';
  static const String stepPhone = 'Phone says \u201cStrap is off\u201d';
  static const String buzzTitle = 'Off-body buzz';
  static const String buzzSub = 'Strap buzzes once';
  static const String buzzUnsupported = "This strap doesn't report this switch.";
  static const String noteTitle = 'Phone note';
  static const String noteSub = 'Shows \u201cStrap is off\u201d';
  static const String notWhileCharging = 'Not while charging.';
  static const String wontBuzz = "Strap won't buzz when removed.";
  static const String connectToChange = 'Connect to change this.';
  static const String stillBuzzes = 'The strap still buzzes.';
  static const String onHero = 'On';
  static const String offHero = 'Off';
  static const String notWatching = 'not watching';
  static const String lastRead = 'last read';
  static const String savingChip = 'saving\u2026';
  static const String disconnectedTitle = 'Strap disconnected';
  static const String reminderNeedsStrap = 'Reminder needs the strap.';
  static const String connect = 'Connect';
  static const String blockedTitle = 'Phone notes blocked';
  static const String allowSub = 'Allow notifications.';
  static const String allow = 'Allow';
  static const String reminderOn = 'Reminder on';
  static const String reminderOff = 'Reminder off';
  static const String couldNotChange = "Couldn't change it";

  /// `on wrist \u00b7 07:12`; OpenPencil draws the plain words when no time is known.
  static String onWristChip(String? time) =>
      time == null ? 'on wrist' : 'on wrist \u00b7 $time';
}
