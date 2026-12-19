/// The words on the low-battery notification.
abstract final class LowBatteryCopy {
  static const String title = 'Strap battery low';
  static String body(int level) => 'Your strap is at $level%. Charge it soon.';
  static const String channelName = 'Strap battery';
  static const String channelDescription = 'Reminder when the strap is low';
}
