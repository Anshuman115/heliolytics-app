import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/modules/profile_edit/controllers/profile_edit_controller.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockProfileService extends Mock
    with _ServiceLifecycle
    implements ProfileService {}

class MockUserProfileStorage extends Mock implements UserProfileStorage {}

/// The values OpenPencil draws in this row, kept in the test fixture so the shared
/// route fixture stays as the other screens read it.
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
    this.savedCopy = false,
  });

  factory ProfileEditFixture.filled() =>
      ProfileEditFixture._(details: filledProfileDetails());

  factory ProfileEditFixture.empty() =>
      ProfileEditFixture._(details: const UserProfileDetails());

  /// The load that never arrives.
  factory ProfileEditFixture.loading() => ProfileEditFixture._(pending: true);

  /// The failed load.
  factory ProfileEditFixture.failed() => ProfileEditFixture._(failing: true);

  /// The served profile is the saved copy: the phone could not reach the
  /// server.
  factory ProfileEditFixture.offline() =>
      ProfileEditFixture._(details: filledProfileDetails(), savedCopy: true);

  final UserProfileDetails? details;
  final bool pending;
  final bool failing;
  final bool savedCopy;

  final ConnectivityState connectivity = ConnectivityState();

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
    if (savedCopy) {
      connectivity.markSavedCopy(DateTime.utc(2026, 12, 11, 5, 49));
    }
    final controller = ProfileEditController(
      profile: profile,
      storage: storage,
      connectivity: connectivity,
    );
    Get.put(controller);
    return controller;
  }
}

/// The twelve OpenPencil frames of the row, filled with OpenPencil's own values.
class ProfileEditOpenPencilFixture {
  final MockProfileService profile = MockProfileService();
  final MockUserProfileStorage storage = MockUserProfileStorage();

  /// Builds the controller for [state] and puts it for the view. The load is
  /// left pending so the state's own values stay on screen.
  ProfileEditController put(ProfileEditState state) {
    when(
      () => profile.fetchProfile(),
    ).thenAnswer((_) => Completer<UserProfileDetails>().future);
    final controller = ProfileEditController(
      profile: profile,
      storage: storage,
      connectivity: ConnectivityState(),
    );
    Get.put(controller);
    controller.loadStatus.value = state == ProfileEditState.loadFailed
        ? LoadStatus.failed
        : LoadStatus.ready;
    controller.offline.value = state == ProfileEditState.offline;
    controller.saveStatus.value = switch (state) {
      ProfileEditState.saving => ProfileSaveStatus.saving,
      ProfileEditState.cloudSaveFailed => ProfileSaveStatus.cloudSaveFailed,
      ProfileEditState.saved => ProfileSaveStatus.saved,
      _ => ProfileSaveStatus.idle,
    };
    _fill(controller, state);
    return controller;
  }

  static void _fill(ProfileEditController controller, ProfileEditState state) {
    final empty = state == ProfileEditState.empty;
    controller.name.value = empty ? '' : 'Anshu Tripathy';
    controller.birthDate.value = empty ? '' : '1991-06-14';
    controller.sex.value = empty ? null : UserProfile.male;
    controller.height.value = empty ? '' : '178';
    controller.weight.value = empty ? '' : '72';
    switch (state) {
      case ProfileEditState.nameTooLong:
        // OpenPencil draws two lines of this name plus the error; the rest scrolls
        // out of the field, so the value keeps OpenPencil's opening words.
        controller.name.value =
            'Anshu Tripathy-Ramanathan Venkatesan Subrahmanyan Iyer '
            'Ramanathan Venkatesan Subrahmanyan Iyer Ramanathan Venkatesan';
      case ProfileEditState.controlCharacters:
        controller.name.value = 'Anshu\u0000Tripathy';
      case ProfileEditState.badDateFormat:
        controller.birthDate.value = '14/06/1991';
      case ProfileEditState.dateBefore1900:
        controller.birthDate.value = '1899-06-14';
      case ProfileEditState.dateInTheFuture:
        controller.birthDate.value = '2031-06-14';
      case ProfileEditState.badHeight:
        controller.height.value = '25';
      case ProfileEditState.badWeight:
        controller.weight.value = '400';
      case ProfileEditState.filled:
      case ProfileEditState.offline:
      case ProfileEditState.loadFailed:
      case ProfileEditState.empty:
      case ProfileEditState.saving:
      case ProfileEditState.cloudSaveFailed:
      case ProfileEditState.saved:
        break;
    }
  }
}
