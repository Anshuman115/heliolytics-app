import 'package:heliolytics/app/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/app/data/models/api_key.dart';

/// A cloud API origin and phone key that passed validation.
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
}
