import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/modules/profile_extras/controllers/profile_extras_controller.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockProfileService extends Mock
    with _ServiceLifecycle
    implements ProfileService {}

/// The extras values the OpenPencil frames hold, in one profile.
UserProfileDetails extrasProfile({
  String? activityLevel,
  bool? onBetaBlockers,
  bool? pregnant,
  int? sleepNeedMin,
  String? sleepNeedSource = 'profile',
}) => UserProfileDetails(
  activityLevel: activityLevel,
  onBetaBlockers: onBetaBlockers,
  pregnant: pregnant,
  sleepNeedMin: sleepNeedMin,
  sleepNeedSource: sleepNeedSource,
);

/// A Profile extras screen with its profile service stubbed.
class ProfileExtrasFixture {
  ProfileExtrasFixture._({
    required this.details,
    this.pending = false,
    this.failing = false,
    this.savedCopy = false,
    this.phoneCopy = false,
  });

  /// A profile with none of the extras chosen.
  factory ProfileExtrasFixture.defaults() =>
      ProfileExtrasFixture._(details: const UserProfileDetails());

  /// The OpenPencil edited frame's values: mid aerobic, beta blockers, 7h 30m.
  factory ProfileExtrasFixture.filled() => ProfileExtrasFixture._(
    details: extrasProfile(
      activityLevel: 'mid',
      onBetaBlockers: true,
      pregnant: false,
      sleepNeedMin: 450,
    ),
  );

  /// The load that never arrives.
  factory ProfileExtrasFixture.loading() =>
      ProfileExtrasFixture._(details: null, pending: true);

  /// The failed load.
  factory ProfileExtrasFixture.failed() =>
      ProfileExtrasFixture._(details: null, failing: true);

  /// The read answered with the phone profile, which holds no extras.
  factory ProfileExtrasFixture.phoneCopy() => ProfileExtrasFixture._(
    details: const UserProfileDetails(),
    phoneCopy: true,
  );

  /// The served profile is the saved copy: the phone could not reach the
  /// server.
  factory ProfileExtrasFixture.offline() => ProfileExtrasFixture._(
    details: const UserProfileDetails(),
    savedCopy: true,
  );

  final UserProfileDetails? details;
  final bool pending;
  final bool failing;
  final bool savedCopy;
  final bool phoneCopy;

  final MockProfileService profile = MockProfileService();
  final ConnectivityState connectivity = ConnectivityState();

  void stubExtrasSave() {
    when(
      () => profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    ).thenAnswer((_) async {});
  }

  ProfileExtrasController put() {
    stubExtrasSave();
    when(() => profile.showingPhoneCopy).thenReturn(phoneCopy.obs);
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
    final controller = ProfileExtrasController(
      profile: profile,
      connectivity: connectivity,
    );
    Get.put(controller);
    return controller;
  }
}

/// The six OpenPencil frames of the row, filled with OpenPencil's own values.
class ProfileExtrasOpenPencilFixture {
  final MockProfileService profile = MockProfileService();

  /// Builds the controller for [state] and puts it for the view. The load is
  /// left pending so the frame's own values stay on screen.
  ProfileExtrasController put({
    bool loading = false,
    bool failed = false,
    bool offline = false,
    ProfileExtrasSaveStatus saveStatus = ProfileExtrasSaveStatus.idle,
    bool betaBlockers = false,
    bool pregnant = false,
    String? level,
    int? need,
  }) {
    when(() => profile.showingPhoneCopy).thenReturn(false.obs);
    when(
      () => profile.fetchProfile(),
    ).thenAnswer((_) => Completer<UserProfileDetails>().future);
    when(
      () => profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    ).thenAnswer((_) async {});
    final controller = ProfileExtrasController(
      profile: profile,
      connectivity: ConnectivityState(),
    );
    Get.put(controller);
    controller.offline.value = offline;
    controller.activityLevel.value = level;
    controller.onBetaBlockers.value = betaBlockers;
    controller.pregnant.value = pregnant;
    controller.sleepNeedMin.value = need;
    controller.saveStatus.value = saveStatus;
    if (failed) {
      controller.loadStatus.value = LoadStatus.failed;
    } else if (!loading) {
      controller.loadStatus.value = LoadStatus.ready;
    }
    return controller;
  }
}
