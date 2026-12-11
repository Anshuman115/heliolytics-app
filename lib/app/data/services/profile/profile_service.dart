import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Profile read and full-replacement write. The write throws on any non-204
/// outcome.
class ProfileService extends ApiService {
  ProfileService(super.config, {super.dio, super.policy, super.signer});

  static const String profilePath = '/api/profile';

  /// The route fixture that stands in while `GET /api/profile` answers 404.
  static const String fixture = 'profile';

  /// The served profile and its settings fields. The route is not served yet,
  /// so a 404 without an error body returns the bundled fixture.
  Future<UserProfileDetails> fetchProfile() async {
    final data = await getJsonObjectOrFixture(profilePath, fixture: fixture);
    return parseModel(profilePath, () => UserProfileDetails.fromJson(data));
  }

  Future<void> submitProfile(UserProfile profile) async {
    final request = await buildJsonPut(profilePath, profile.toWireJson());
    final response = await send(request, await requireApiKey());
    if (response.statusCode == 204) return;
    throw ApiException.forResponse(path: profilePath, response: response);
  }

  /// Stores the three preference fields the Preferences screen edits, alone,
  /// so the other profile fields are untouched: `metric` or `imperial`,
  /// `24h` or `12h`, and `monday`, `sunday` or `saturday`. The write throws
  /// on any non-204 outcome for Retry to use.
  Future<void> submitPreferences({
    required String units,
    required String timeFormat,
    required String weekStart,
  }) async {
    final request = await buildJsonPut(profilePath, {
      'units': units,
      'timeFormat': timeFormat,
      'weekStart': weekStart,
    });
    final response = await send(request, await requireApiKey());
    if (response.statusCode == 204) return;
    throw ApiException.forResponse(path: profilePath, response: response);
  }

  /// Stores the sleep need the plan reads, alone, so the other profile fields
  /// are untouched. Null hands the need back to the age default. A 4xx throws
  /// with the server code and message.
  Future<void> submitSleepNeed(int? sleepNeedMin) async {
    final request = await buildJsonPut(profilePath, {
      'sleepNeedMin': sleepNeedMin,
    });
    final response = await send(request, await requireApiKey());
    if (response.statusCode == 204) return;
    throw ApiException.forResponse(path: profilePath, response: response);
  }

  /// Stores the four Profile extras fields, alone, so the other profile
  /// fields are untouched: the activity level, the beta blocker and pregnant
  /// flags, and the sleep need. A null activity level clears the choice and a
  /// null sleep need hands the need back to the age default. A 4xx throws
  /// with the server code and message.
  Future<void> submitProfileExtras({
    required String? activityLevel,
    required bool onBetaBlockers,
    required bool pregnant,
    required int? sleepNeedMin,
  }) async {
    final request = await buildJsonPut(profilePath, {
      'activityLevel': activityLevel,
      'onBetaBlockers': onBetaBlockers,
      'pregnant': pregnant,
      'sleepNeedMin': sleepNeedMin,
    });
    final response = await send(request, await requireApiKey());
    if (response.statusCode == 204) return;
    throw ApiException.forResponse(path: profilePath, response: response);
  }
}

final profileServiceProvider = Provider<ProfileService>((ref) {
  return ProfileService(ref.watch(apiConfigStorageProvider));
});
