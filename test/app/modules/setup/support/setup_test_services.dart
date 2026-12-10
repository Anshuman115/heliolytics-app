import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/app/modules/setup/controllers/setup_controller.dart';

class MockSetupStateService extends Mock implements SetupStateService {}

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockBandSessionService extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class MockProfileService extends Mock
    with _ServiceLifecycle
    implements ProfileService {}

/// A real [SetupController] wired to mocked setup services.
///
/// Set [profile] before [create] to prefill About you through the load path.
class SetupTestServices {
  SetupTestServices() {
    when(() => setup.readProfile()).thenAnswer((_) async => profile);
    when(() => setup.saveProfile(any())).thenAnswer((_) async {});
    when(() => setup.saveAuthKey(any())).thenAnswer((_) async {});
    when(
      () => band.bluetoothState(),
    ).thenAnswer((_) async => BandRadioState.off);
    when(() => band.bluetoothChanges).thenAnswer((_) => changes.stream);
    when(() => band.turnBluetoothOn()).thenAnswer((_) async {});
    when(() => profileService.submitProfile(any())).thenAnswer((_) async {});
  }

  final MockSetupStateService setup = MockSetupStateService();
  final MockBandSessionService band = MockBandSessionService();
  final MockProfileService profileService = MockProfileService();
  final StreamController<BandRadioState> changes =
      StreamController<BandRadioState>.broadcast();

  UserProfile? profile;

  SetupController create() {
    Get.put<ProfileService>(profileService);
    return SetupController(setup: setup, band: band);
  }

  Future<void> dispose() => changes.close();
}
