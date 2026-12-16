import 'package:heliolytics/app/data/models/api_config.dart';

/// A valid Cloud API config for tests that build an API service but never
/// read what it sends to.
final ApiConfig testApiConfig = ApiConfig.parse(
  'https://example.test',
  'phone.${'0' * 64}',
);
