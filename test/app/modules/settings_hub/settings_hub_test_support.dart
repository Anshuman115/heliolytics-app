import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/app/app_version_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/modules/settings_hub/controllers/settings_hub_controller.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockProfile extends Mock
    with _ServiceLifecycle
    implements ProfileService {}

const String hubDay = '2026-12-11';

const UserProfileDetails hubProfile = UserProfileDetails(
  units: 'metric',
  timeFormat: '24h',
  weekStart: 'monday',
  heightCm: 178,
  weightKg: 72,
);

/// Registers the Settings hub's services and controller over mocks.
class SettingsHubFixture {
  SettingsHubFixture._({
    required this.profile,
    required this.version,
    required this.connectivity,
    this.additionalFixes = 0,
  });

  final ProfileService profile;
  final AppVersionService version;
  final ConnectivityState connectivity;
  final int additionalFixes;

  static SettingsHubFixture _base({int additionalFixes = 0}) {
    final profile = _MockProfile();
    when(() => profile.fetchProfile()).thenAnswer((_) async => hubProfile);
    final version = AppVersionService()..version.value = '1.0.2';
    return SettingsHubFixture._(
      profile: profile,
      version: version,
      connectivity: ConnectivityState(),
      additionalFixes: additionalFixes,
    );
  }

  factory SettingsHubFixture.list() => _base();

  factory SettingsHubFixture.warning() => _base(additionalFixes: 1);

  factory SettingsHubFixture.offline() {
    final fixture = _base();
    fixture.connectivity.markSavedCopy(DateTime(2026, 12, 11, 9));
    return fixture;
  }

  factory SettingsHubFixture.loading() {
    final fixture = _base();
    when(
      () => fixture.profile.fetchProfile(),
    ).thenAnswer((_) => Completer<UserProfileDetails>().future);
    return fixture;
  }

  /// Puts the services and starts the controller, as the route binding does.
  SettingsHubController put() {
    Get.put<ProfileService>(profile, permanent: true);
    Get.put<AppVersionService>(version, permanent: true);
    Get.put<ConnectivityState>(connectivity, permanent: true);
    return Get.put<SettingsHubController>(
      SettingsHubController(
        profile: profile,
        version: version,
        connectivity: connectivity,
        additionalFixes: additionalFixes,
      ),
    );
  }
}
