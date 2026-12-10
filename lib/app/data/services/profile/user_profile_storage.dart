import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const String userProfileStorageKey = 'heliolytics.user_profile';
const String onboardingCompleteStorageKey = 'heliolytics.onboarding_complete';

/// Local profile storage. An unreadable profile reads as no profile.
class UserProfileStorage {
  UserProfileStorage(this._store);

  final AuthKeyStore _store;

  Future<UserProfile?> readProfile() async {
    final raw = await _store.read(userProfileStorageKey);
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
    await _store.write(userProfileStorageKey, jsonEncode(profile.toWireJson()));
  }

  Future<bool> isOnboardingComplete() async {
    final v = await _store.read(onboardingCompleteStorageKey);
    return v == '1';
  }

  Future<void> markOnboardingComplete() =>
      _store.write(onboardingCompleteStorageKey, '1');
}

final userProfileStorageProvider = Provider<UserProfileStorage>((ref) {
  return UserProfileStorage(ref.watch(authKeyStoreProvider));
});
