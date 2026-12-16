import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test('a profile round-trips through the settings store', () async {
    final storage = UserProfileStorage(await openMemorySettings());

    await storage.saveProfile(const UserProfile(name: 'New', heightCm: 180));
    await storage.markOnboardingComplete();

    final loaded = await storage.readProfile();
    expect(loaded?.name, 'New');
    expect(loaded?.heightCm, 180);
    expect(await storage.isOnboardingComplete(), isTrue);
  });

  test('an unparseable stored profile reads as no profile', () async {
    final storage = UserProfileStorage(
      await openMemorySettings({userProfileStorageKey: '{"name":'}),
    );

    expect(await storage.readProfile(), isNull);
    expect(await storage.isOnboardingComplete(), isFalse);
  });

  test('an absent profile reads as null', () async {
    final storage = UserProfileStorage(await openMemorySettings());

    expect(await storage.readProfile(), isNull);
  });
}
