/// The words the Cloud API screen puts around its values.
abstract final class CloudApiCopy {
  static const String title = 'Cloud API';
  static const String caption = 'CLOUD API';
  static const String hero = 'Heliolytics cloud';
  static const String loadingTitle = 'Loading\u2026';
  static const String noSettings = 'No settings';
  static const String loadFailed = "Settings didn't load.";

  static const String noteOwnServer = 'your own server';
  static const String noteCheckConnection = 'check your connection';

  static const String baseUrlCaption = 'BASE URL';
  static const String phoneKeyCaption = 'PHONE API KEY';

  /// The short messages OpenPencil draws under a field, by parse issue.
  static const String urlIssue = 'Needs https:// and host.';
  static const String keyIssue = 'Invalid phone key.';

  static const String notTested = 'Not tested';
  static const String contactingServer = 'Contacting server';
  static const String connected = 'Connected';
  static const String noAnswer = 'No answer';
  static const String checkUrlAndKey = 'Check URL and key.';

  static const String testConnection = 'Test connection';
  static const String testing = 'Testing\u2026';
  static const String save = 'Save';
  static const String saving = 'Saving\u2026';
  static const String tryAgain = 'Try again';

  static const String savedToast = 'API settings saved.';
  static const String saveFailedToast = 'API settings not saved.';

  static const String maskedKeySuffix = '\u2026';
  static const String millisecondsUnit = 'ms';

  /// `phone.9f2c…`: the key id and the first four secret characters.
  static String maskKey(String raw) {
    final value = raw.trim();
    final dot = value.indexOf('.');
    if (dot <= 0 || dot == value.length - 1) return value;
    final secret = value.substring(dot + 1);
    final shown = secret.length > 4 ? secret.substring(0, 4) : secret;
    return '${value.substring(0, dot)}.$shown$maskedKeySuffix';
  }

  /// `128 ms`.
  static String latency(int milliseconds) => '$milliseconds $millisecondsUnit';
}
