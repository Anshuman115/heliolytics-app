import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'package:heliolytics/app/data/models/api_key.dart';
import 'package:heliolytics/app/data/services/api/api_endpoint_policy.dart';

/// The Cloud API origin and phone key the app was built with, validated once
/// at startup.
class ApiConfig {
  const ApiConfig._(this.baseUrl, this.apiKey, this.origin, this.key);

  final String baseUrl;
  final String apiKey;

  /// The origin [baseUrl] parsed to.
  final Uri origin;

  /// The phone key [apiKey] parsed to, already checked for `kid.secret`.
  final ApiKey key;

  /// Throws [ApiEndpointException] or [ApiKeyFormatException] on bad input.
  factory ApiConfig.parse(String url, String apiKey) {
    final baseUrl = url.trim();
    final keyText = apiKey.trim();
    final origin = ApiEndpointPolicy.current.parseOrigin(baseUrl);
    final key = ApiKey.parsePhone(keyText);
    return ApiConfig._(baseUrl, keyText, origin, key);
  }

  /// A placeholder for demo mode, where nothing leaves the phone.
  factory ApiConfig.demo() =>
      ApiConfig.parse('https://demo.invalid', '${ApiKey.phoneKid}.${'0' * 64}');

  /// Origin plus a key fingerprint: the identity prepared bytes were signed
  /// for. A different value means earlier bytes must not be sent.
  String get destination => '$origin\n${sha256.convert(utf8.encode(apiKey))}';
}
