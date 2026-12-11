import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/modules/profile_edit/controllers/profile_edit_controller.dart';

class MockProfileService extends Mock implements ProfileService {}

class MockUserProfileStorage extends Mock implements UserProfileStorage {}

/// The profile the route fixture serves, as the form shows it.
UserProfileDetails filledProfileDetails() => UserProfileDetails(
  name: 'Anshu Tripathy',
  birthDate: DateTime.utc(1991, 6, 14),
  sex: 'male',
  heightCm: 178,
  weightKg: 72,
);

/// A Profile edit screen with its two services stubbed.
class ProfileEditFixture {
  ProfileEditFixture._({
    this.details,
    this.pending = false,
    this.failing = false,
  });

  factory ProfileEditFixture.filled() =>
      ProfileEditFixture._(details: filledProfileDetails());

  factory ProfileEditFixture.empty() =>
      ProfileEditFixture._(details: const UserProfileDetails());

  /// The load that never arrives.
  factory ProfileEditFixture.loading() => ProfileEditFixture._(pending: true);

  /// The failed load.
  factory ProfileEditFixture.failed() => ProfileEditFixture._(failing: true);

  final UserProfileDetails? details;
  final bool pending;
  final bool failing;

  final MockProfileService profile = MockProfileService();
  final MockUserProfileStorage storage = MockUserProfileStorage();

  ProfileEditController put() {
    registerFallbackValue(const UserProfile());
    when(() => storage.saveProfile(any())).thenAnswer((_) async {});
    when(() => profile.submitProfile(any())).thenAnswer((_) async {});
    if (pending) {
      when(
        () => profile.fetchProfile(),
      ).thenAnswer((_) => Completer<UserProfileDetails>().future);
    } else if (failing) {
      when(() => profile.fetchProfile()).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: ProfileService.profilePath,
        ),
      );
    } else {
      when(() => profile.fetchProfile()).thenAnswer((_) async => details!);
    }
    final controller = ProfileEditController(
      profile: profile,
      storage: storage,
    );
    Get.put(controller);
    return controller;
  }
}
