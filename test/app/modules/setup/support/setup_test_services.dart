import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/models/zepp_sign_in.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/app/data/services/strap/link/band_scanner.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/setup/controllers/bluetooth_controller.dart';
import 'package:heliolytics/app/modules/setup/controllers/connect_controller.dart';
import 'package:heliolytics/app/modules/setup/controllers/find_strap_controller.dart';
import 'package:heliolytics/app/modules/setup/controllers/first_sync_controller.dart';
import 'package:heliolytics/app/modules/setup/controllers/permission_controller.dart';
import 'package:heliolytics/app/modules/setup/controllers/setup_controller.dart';

import '../../auth_key/auth_key_test_support.dart' show MockZeppSignInService;

class MockSetupStateService extends Mock implements SetupStateService {}

class MockSetupPermissions extends Mock implements SetupPermissions {}

class MockBandLease extends Mock implements BandLease {}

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

class MockSyncOrchestratorService extends Mock
    with _ServiceLifecycle
    implements SyncOrchestratorService {}

/// A permission controller whose states the test sets directly, without the
/// load read overwriting them.
class StagedPermissionController extends PermissionController {
  StagedPermissionController({required super.permissions});

  @override
  Future<void> load() async {}
}

/// A find strap controller that does not start a scan on its own.
class StagedFindStrapController extends FindStrapController {
  StagedFindStrapController({required super.band});

  @override
  Future<void> scan() async {}
}

/// A connect controller that reads the stored strap but stays where the test
/// puts it instead of connecting on its own.
class StagedConnectController extends ConnectController {
  StagedConnectController({required super.band});

  @override
  Future<void> load() async {}
}

/// A real [SetupController] and the three setup scan-row controllers wired to
/// mocked setup services.
///
/// Set [profile] before [create] to prefill About you through the load path.
class SetupTestServices {
  SetupTestServices() {
    when(() => setup.readProfile()).thenAnswer((_) async => profile);
    when(() => setup.saveProfile(any())).thenAnswer((_) async {});
    when(() => setup.saveAuthKey(any())).thenAnswer((_) async {});
    when(() => setup.readAuthKey()).thenAnswer((_) async => savedAuthKey);
    when(
      () => zepp.availability(),
    ).thenAnswer((_) async => ZeppSignInCapability(available: zeppAvailable));
    when(
      () => band.bluetoothState(),
    ).thenAnswer((_) async => BandRadioState.off);
    when(() => band.bluetoothChanges).thenAnswer((_) => changes.stream);
    when(() => band.turnBluetoothOn()).thenAnswer((_) async {});
    when(() => profileService.submitProfile(any())).thenAnswer((_) async {});
    when(
      () => permissions.nearbyStatus(),
    ).thenAnswer((_) async => permissionStatus);
    when(() => permissions.requestNearby()).thenAnswer((_) async {});
    when(() => permissions.openSettings()).thenAnswer((_) async {});
  }

  /// Wires the Find strap and Connect services. Tests that need those screens
  /// call this after registering the fallback values their matchers use.
  void wireScanRow() {
    when(() => band.scanResults).thenAnswer((_) => hits.stream);
    when(() => band.startScan(window: any(named: 'window'))).thenAnswer((_) {
      final window = Completer<void>();
      scanWindow = window;
      return window.future;
    });
    when(() => band.stopScan()).thenAnswer((_) async {
      stops++;
    });
    when(
      () => band.pairWith(any(), name: any(named: 'name')),
    ).thenAnswer((_) async {
      paired = true;
    });
    when(() => band.connectPhase).thenAnswer((_) => phase);
    when(() => band.snapshot).thenAnswer((_) => snapshot);
    when(() => band.savedStrapName()).thenAnswer((_) async => strapName);
    when(() => band.savedStrapMac()).thenAnswer((_) async => strapMac);
    when(() => band.savedBattery()).thenAnswer((_) async => battery);
    when(() => band.open(any())).thenAnswer((_) {
      final error = openError;
      if (error != null) return Future<BandLease>.error(error);
      return openGate.future;
    });
    when(() => lease.release()).thenReturn(null);
  }

  final MockSetupStateService setup = MockSetupStateService();
  final MockBandSessionService band = MockBandSessionService();
  final MockProfileService profileService = MockProfileService();
  final MockSetupPermissions permissions = MockSetupPermissions();
  final MockBandLease lease = MockBandLease();
  final MockSyncOrchestratorService sync = MockSyncOrchestratorService();
  final MockZeppSignInService zepp = MockZeppSignInService();

  /// What the Zepp sign in capability reports; read when the controller loads.
  bool zeppAvailable = false;
  final StreamController<BandRadioState> changes =
      StreamController<BandRadioState>.broadcast();
  final StreamController<List<BandScanHit>> hits =
      StreamController<List<BandScanHit>>.broadcast();
  final phase = Rx<BandConnectPhase?>(null);
  final snapshot = Rx(const BandSessionSnapshot());

  UserProfile? profile;
  String? savedAuthKey;
  SetupPermissionStatus permissionStatus = SetupPermissionStatus.askable;
  Completer<void>? scanWindow;
  bool paired = false;
  int stops = 0;
  Completer<BandLease> openGate = Completer<BandLease>();
  Object? openError;
  int? battery;
  String? strapName = 'Helio Strap ..A3F2';
  String? strapMac = 'AA:BB:CC:DD:EE:FF';

  /// The started scan window, failed like the phone would.
  void failScan(Object error) {
    final window = scanWindow;
    if (window == null || window.isCompleted) return;
    window.completeError(error);
  }

  void endScan() {
    final window = scanWindow;
    if (window == null || window.isCompleted) return;
    window.complete();
  }

  void completeConnect() => openGate.complete(lease);

  void nextConnect() {
    openError = null;
    openGate = Completer<BandLease>();
  }

  SetupController create() {
    Get.put<ProfileService>(profileService);
    return SetupController(setup: setup, zepp: zepp);
  }

  BluetoothController bluetoothController() => BluetoothController(band: band);

  StagedPermissionController stagedPermission() =>
      StagedPermissionController(permissions: permissions);

  PermissionController permissionController() =>
      PermissionController(permissions: permissions);

  StagedFindStrapController stagedFindStrap() =>
      StagedFindStrapController(band: band);

  FindStrapController findStrapController() => FindStrapController(band: band);

  StagedConnectController stagedConnect() => StagedConnectController(band: band);

  ConnectController connectController() => ConnectController(band: band);

  /// A first sync controller whose run finishes at once.
  FirstSyncController firstSyncController() {
    when(
      () => sync.startSetupSync(),
    ).thenAnswer((_) async => const SyncAccepted());
    return FirstSyncController(sync: sync);
  }

  Future<void> dispose() async {
    await changes.close();
    await hits.close();
  }
}
