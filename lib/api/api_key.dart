import 'dart:typed_data';

/// Raised when a Settings API key is not a usable `phone` credential.
class ApiKeyFormatException implements Exception {
  const ApiKeyFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Parsed `kid.secret` API key. Only the `phone` kid is accepted by the app.
class ApiKey {
  ApiKey._(this.kid, this.secretBytes);

  static const String phoneKid = 'phone';

  static final RegExp _kidPattern = RegExp(r'^[a-z][a-z0-9-]{1,15}$');
  static final RegExp _secretPattern = RegExp(r'^[0-9a-f]{64}$');

  final String kid;
  final Uint8List secretBytes;

  /// Parses the C5 `kid.secret` grammar without restricting the kid.
  factory ApiKey.parse(String raw) {
    final value = raw.trim();
    final dot = value.indexOf('.');
    if (dot <= 0 || dot != value.lastIndexOf('.')) {
      throw const ApiKeyFormatException(
        'The API key must look like phone.<64 hex characters>.',
      );
    }
    final kid = value.substring(0, dot);
    final secret = value.substring(dot + 1);
    if (!_kidPattern.hasMatch(kid)) {
      throw const ApiKeyFormatException('The API key has an invalid key id.');
    }
    if (!_secretPattern.hasMatch(secret)) {
      throw const ApiKeyFormatException(
        'The API key secret must be 64 lowercase hex characters.',
      );
    }
    return ApiKey._(kid, _decodeHex(secret));
  }

  /// Parses a Settings value, which must be a `phone` key.
  factory ApiKey.parsePhone(String raw) {
    final key = ApiKey.parse(raw);
    if (key.kid != phoneKid) {
      throw const ApiKeyFormatException(
        'This app needs the phone API key. Re-enter the new phone API key.',
      );
    }
    return key;
  }

  /// Returns null when [raw] is a valid phone key, otherwise the reason.
  static String? validatePhone(String raw) {
    try {
      ApiKey.parsePhone(raw);
      return null;
    } on ApiKeyFormatException catch (error) {
      return error.message;
    }
  }

  static Uint8List _decodeHex(String hex) {
    final out = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }
}
