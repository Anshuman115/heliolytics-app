import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/data/models/api_key.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';

class ApiConfigForm {
  const ApiConfigForm({this.url = '', this.apiKey = '', this.keyError});

  final String url;
  final String apiKey;

  /// Why the stored key is unusable, or null when it is valid or absent.
  final String? keyError;
}

final apiConfigFormProvider = FutureProvider.autoDispose<ApiConfigForm>((
  ref,
) async {
  final storage = ref.read(apiConfigStorageProvider);
  final url = await storage.read(apiBaseUrlStorageKey);
  final key = await storage.read(apiKeyStorageKey);
  final keyError = key == null ? null : ApiKey.validatePhone(key);
  return ApiConfigForm(url: url ?? '', apiKey: key ?? '', keyError: keyError);
});
