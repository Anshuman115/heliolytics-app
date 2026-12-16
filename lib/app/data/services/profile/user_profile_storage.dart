import 'dart:convert';


import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

const String userProfileStorageKey = 'heliolytics.user_profile';
const String onboardingCompleteStorageKey = 'heliolytics.onboarding_complete';

/// Local profile storage. An unreadable profile reads as no profile.
class UserProfileStorage {
  UserProfileStorage(this._store);

  final SettingsStore _store;

  Future<UserProfile?> readProfile() async {
    final raw = _store.getString(userProfileStorageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return UserProfile.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> saveProfile(UserProfile profile) async {
    await _store.set(userProfileStorageKey, jsonEncode(profile.toWireJson()));
  }

  Future<bool> isOnboardingComplete() async {
    return _store.getBool(onboardingCompleteStorageKey) ?? false;
  }

  Future<void> markOnboardingComplete() =>
      _store.set(onboardingCompleteStorageKey, true);
}
