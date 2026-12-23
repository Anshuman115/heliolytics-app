import 'package:heliolytics/data/services/strap/auth/auth_key_validator.dart';

/// The words the Auth key screen puts around its key.
abstract final class AuthKeyCopy {
  static const String back = 'Back';
  static const String clearKey = 'Clear key';
  static const String showKey = 'Show key';
  static const String hideKey = 'Hide key';
  static const String title = 'Auth key';
  static const String caption = 'AMAZFIT AUTH KEY';
  static const String note = 'stored on this device';
  static const String footnote = 'Replaces the old key when saved.';
  static const String hint = '32 hex characters';

  static const String save = 'Save';
  static const String saving = 'Saving\u2026';
  static const String savedToast = 'Auth key saved';

  static const String failedTitle = 'Key not saved';
  static const String failedSubtitle = "Couldn't save. Try again.";

  static const String notHex = 'Hex only: 0-9, a-f.';

  /// The line under the key, or null when the key has no problem.
  static String? message(AuthKeyIssue? issue, int length) => switch (issue) {
    null => null,
    AuthKeyIssue.wrongLength => 'Needs 32 characters (got $length).',
    AuthKeyIssue.notHex => notHex,
  };
}
