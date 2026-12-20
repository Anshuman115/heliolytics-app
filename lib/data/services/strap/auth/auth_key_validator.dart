import 'dart:typed_data';

/// Why an auth key is not usable. The screen supplies its own copy.
enum AuthKeyIssue { wrongLength, notHex }

class AuthKeyValidator {
  static final RegExp _hex = RegExp(r'^[0-9a-f]{32}$');

  /// The first problem with [key], or null when it is 32 hex characters.
  static AuthKeyIssue? issue(String key) {
    final n = normalize(key);
    if (n.length != 32) return AuthKeyIssue.wrongLength;
    if (!_hex.hasMatch(n)) return AuthKeyIssue.notHex;
    return null;
  }

  static String? validate(String key) {
    final n = normalize(key);
    return switch (issue(key)) {
      null => null,
      AuthKeyIssue.wrongLength =>
        'Auth key must be exactly 32 hex characters (got ${n.length}).',
      AuthKeyIssue.notHex =>
        'Auth key must contain only hex characters (0-9, a-f).',
    };
  }

  static String normalize(String key) => key.trim().toLowerCase();

  static Uint8List toBytes(String key) {
    final reason = validate(key);
    if (reason != null) throw FormatException('Invalid auth key: $reason');
    final n = normalize(key);
    final bytes = Uint8List(16);
    for (var i = 0; i < 16; i++) {
      bytes[i] = int.parse(n.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return bytes;
  }
}
