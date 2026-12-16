import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/zepp_sign_in.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/auth_key/controllers/auth_key_controller.dart';

/// The key OpenPencil draws, in the four lines of eight.
const String authKeyValue = 'a3f29c41d77b02e85b1ac6f08d334e72';

/// OpenPencil's wrong length frame: the first two lines only.
const String authKeyShortValue = 'a3f29c41d77b02e8';

/// OpenPencil's not hex frame: a full key with a `z` in the second line.
const String authKeyNotHexValue = 'a3f29c41d77bz2e85b1ac6f08d334e72';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockAuthKeyStorage extends Mock implements AuthKeyStorage {}

class MockBandSessionService extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class MockSyncOrchestratorService extends Mock
    with _ServiceLifecycle
    implements SyncOrchestratorService {}

class MockZeppSignInService extends Mock
    with _ServiceLifecycle
    implements ZeppSignInService {}

/// An Auth key screen with its four services stubbed.
class AuthKeyFixture {
  AuthKeyFixture._({
    this.storedKey,
    this.reveal = false,
    this.zeppAvailable = false,
    this.saveFails = false,
    this.pairingFails = false,
    this.savePending = false,
  });

  /// No key on the phone yet.
  factory AuthKeyFixture.empty() => AuthKeyFixture._();

  /// A stored key; [reveal] draws it plainly like OpenPencil's key shown frame.
  factory AuthKeyFixture.stored({bool reveal = false}) =>
      AuthKeyFixture._(storedKey: authKeyValue, reveal: reveal);

  /// A build where signing in to Zepp can return a key.
  factory AuthKeyFixture.zeppReady() =>
      AuthKeyFixture._(storedKey: authKeyValue, zeppAvailable: true);

  /// A save that never answers.
  factory AuthKeyFixture.saving() => AuthKeyFixture._(savePending: true);

  /// The save the storage refuses.
  factory AuthKeyFixture.saveFailed() => AuthKeyFixture._(saveFails: true);

  /// The save where the strap link refuses the hand-off.
  factory AuthKeyFixture.pairingFailed() =>
      AuthKeyFixture._(pairingFails: true);

  final String? storedKey;
  final bool reveal;
  final bool zeppAvailable;
  final bool saveFails;
  final bool pairingFails;
  final bool savePending;

  final MockAuthKeyStorage auth = MockAuthKeyStorage();
  final MockBandSessionService band = MockBandSessionService();
  final MockSyncOrchestratorService sync = MockSyncOrchestratorService();
  final MockZeppSignInService zepp = MockZeppSignInService();

  AuthKeyController put() {
    when(() => auth.read()).thenAnswer((_) async => storedKey);
    when(
      () => zepp.availability(),
    ).thenAnswer((_) async => ZeppSignInCapability(available: zeppAvailable));
    if (savePending) {
      when(() => auth.save(any())).thenAnswer((_) => Completer<void>().future);
    } else if (saveFails) {
      when(
        () => auth.save(any()),
      ).thenAnswer((_) async => throw StateError('no storage'));
    } else {
      when(() => auth.save(any())).thenAnswer((_) async {});
    }
    if (pairingFails) {
      when(
        () => band.pairingChanged(),
      ).thenAnswer((_) async => throw StateError('no link'));
    } else {
      when(() => band.pairingChanged()).thenAnswer((_) async {});
    }
    when(() => sync.scheduleAutoConnect()).thenAnswer((_) async {});
    final controller = AuthKeyController(
      auth: auth,
      band: band,
      sync: sync,
      zepp: zepp,
    );
    Get.put(controller);
    if (reveal) controller.toggleMasked();
    return controller;
  }
}

/// The seven OpenPencil frames, set straight on the controller so the values stay.
class AuthKeyOpenPencilFixture {
  final MockAuthKeyStorage auth = MockAuthKeyStorage();
  final MockBandSessionService band = MockBandSessionService();
  final MockSyncOrchestratorService sync = MockSyncOrchestratorService();
  final MockZeppSignInService zepp = MockZeppSignInService();

  AuthKeyController put(AuthKeyPageState state) {
    // The load stays pending, so the frame's own values stay on screen.
    when(() => auth.read()).thenAnswer((_) => Completer<String?>().future);
    when(
      () => zepp.availability(),
    ).thenAnswer((_) => Completer<ZeppSignInCapability>().future);
    final controller = AuthKeyController(
      auth: auth,
      band: band,
      sync: sync,
      zepp: zepp,
    );
    Get.put(controller);
    switch (state) {
      case AuthKeyPageState.empty:
        break;
      case AuthKeyPageState.wrongLength:
        controller.setDraft(authKeyShortValue);
      case AuthKeyPageState.notHex:
        controller.setDraft(authKeyNotHexValue);
      case AuthKeyPageState.keyShown:
        controller.savedKey.value = authKeyValue;
        controller.toggleMasked();
      case AuthKeyPageState.filledFromZepp:
        controller.fillFromZepp(authKeyValue);
      case AuthKeyPageState.saving:
        controller.setDraft(authKeyValue);
        controller.saveStatus.value = AuthKeySaveStatus.saving;
      case AuthKeyPageState.saveFailed:
        controller.setDraft(authKeyValue);
        controller.saveStatus.value = AuthKeySaveStatus.failed;
      case AuthKeyPageState.saved:
        controller.savedKey.value = authKeyValue;
        controller.saveStatus.value = AuthKeySaveStatus.saved;
    }
    return controller;
  }
}
