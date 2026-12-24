import 'dart:convert';

import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';

const String userProfileStorageKey = 'heliolytics.user_profile';
const String profileOwedStorageKey = 'heliolytics.profile_owed';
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

  /// The fields the owner edited that no server has accepted yet, by wire
  /// name. Empty when nothing is owed or the record is unreadable.
  Map<String, dynamic> readOwed() {
    final raw = _store.getString(profileOwedStorageKey);
    if (raw == null) return const {};
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return const {};
    }
  }

  /// Adds [fields] to what is owed, over older values of the same fields.
  Future<void> owe(Map<String, dynamic> fields) async {
    if (fields.isEmpty) return;
    await _writeOwed({...readOwed(), ...fields});
  }

  /// Stops owing each of [fields] still holding that value. A field edited
  /// again since stays owed.
  Future<void> settle(Map<String, dynamic> fields) async {
    final owed = readOwed();
    if (owed.isEmpty) return;
    await _writeOwed({
      for (final MapEntry(:key, :value) in owed.entries)
        if (!fields.containsKey(key) || fields[key] != value) key: value,
    });
  }

  Future<void> _writeOwed(Map<String, dynamic> owed) =>
      _store.set(profileOwedStorageKey, owed.isEmpty ? null : jsonEncode(owed));

  Future<bool> isOnboardingComplete() async {
    return _store.getBool(onboardingCompleteStorageKey) ?? false;
  }

  Future<void> markOnboardingComplete() =>
      _store.set(onboardingCompleteStorageKey, true);
}
