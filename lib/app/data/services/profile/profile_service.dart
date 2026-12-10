import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Full-replacement profile write. Throws on any non-204 outcome.
class ProfileService extends ApiService {
  ProfileService(super.config, {super.dio, super.policy, super.signer});

  static const String profilePath = '/api/profile';

  Future<void> submitProfile(UserProfile profile) async {
    final request = await buildJsonPut(profilePath, profile.toWireJson());
    final response = await send(request, await requireApiKey());
    if (response.statusCode == 204) return;
    throw ApiException.forResponse(path: profilePath, response: response);
  }
}

final profileServiceProvider = Provider<ProfileService>((ref) {
  return ProfileService(ref.watch(apiConfigStorageProvider));
});
