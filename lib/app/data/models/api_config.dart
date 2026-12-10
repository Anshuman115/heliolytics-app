import 'package:heliolytics/app/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/app/data/models/api_key.dart';

/// A cloud API origin and phone key that passed validation.
class ApiConfig {
  const ApiConfig._(this.baseUrl, this.apiKey);

  final String baseUrl;
  final String apiKey;

  /// Throws [ApiEndpointException] or [ApiKeyFormatException] on bad input.
  factory ApiConfig.parse(String url, String apiKey) {
    final baseUrl = url.trim();
    final key = apiKey.trim();
    ApiEndpointPolicy.current.parseOrigin(baseUrl);
    final problem = ApiKey.validatePhone(key);
    if (problem != null) throw ApiKeyFormatException(problem);
    return ApiConfig._(baseUrl, key);
  }
}
