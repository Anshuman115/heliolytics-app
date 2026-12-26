// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/auth_key/controllers/auth_key_controller.dart';
import 'package:heliolytics/modules/setup/controllers/connect_controller.dart';
import 'package:heliolytics/modules/setup/controllers/find_strap_controller.dart';
import 'package:heliolytics/modules/setup/controllers/permission_controller.dart';
import 'package:heliolytics/modules/setup/controllers/sync_interrupted_controller.dart';
import 'package:heliolytics/modules/setup/views/about_you_view.dart';
import 'package:heliolytics/modules/setup/views/auth_key_view.dart';
import 'package:heliolytics/modules/setup/views/bluetooth_view.dart';
import 'package:heliolytics/modules/setup/views/connect_view.dart';
import 'package:heliolytics/modules/setup/views/find_strap_view.dart';
import 'package:heliolytics/modules/setup/views/first_sync_view.dart';
import 'package:heliolytics/modules/setup/views/permission_view.dart';
import 'package:heliolytics/modules/setup/views/sync_interrupted_view.dart';
import 'package:heliolytics/modules/setup/views/welcome_view.dart';

import '../../../support/large_text.dart';
import '../../auth_key/auth_key_test_support.dart';
import '../support/setup_test_services.dart';

SetupTestServices _services() {
  final services = SetupTestServices();
  addTearDown(services.dispose);
  return services;
}

const ScanDevice _strap = ScanDevice(
  id: 'AA:BB:CC:DD:A3:F2',
  name: 'Helio Strap ..A3F2',
  rssi: -48,
  isStrap: true,
  near: true,
);

const ScanDevice _watch = ScanDevice(
  id: 'AA:BB:CC:DD:EE:02',
  name: 'Mi Band 7',
  rssi: -82,
  isStrap: false,
  near: false,
);

Widget _permission(SetupPermissionState state, {bool failed = false}) {
  final controller = _services().stagedPermission();
  controller.state.value = state;
  controller.requestFailed.value = failed;
  Get.put<PermissionController>(controller);
  return const PermissionView();
}

Widget _find(FindStrapState state, List<ScanDevice> devices) {
  final controller = (_services()..wireScanRow()).stagedFindStrap();
  controller.state.value = state;
  controller.devices.assignAll(devices);
  Get.put<FindStrapController>(controller);
  return const FindStrapView();
}

Widget _connect(ConnectState state, {String? failure, BandFailure? cause}) {
  final controller = (_services()..wireScanRow()).stagedConnect();
  controller.state.value = state;
  controller.strapName.value = 'Helio Strap ..A3F2';
  controller.battery.value = 84;
  controller.failureMessage.value = failure;
  controller.failure.value = cause;
  Get.put<ConnectController>(controller);
  return const ConnectView();
}

Widget _authKey(AuthKeyPageState state) {
  AuthKeyOpenPencilFixture().put(state);
  return const AuthKeyView();
}

final Map<String, Widget Function()> setupPages = {
  'welcome': () {
    Get.put(_services().create());
    return const WelcomeView();
  },
  'about-you': () {
    final services = _services()
      ..profile = UserProfile(
        name: 'Anshu Tripathy',
        birthDate: DateTime.utc(1991, 6, 14),
        sex: UserProfile.male,
        heightCm: 178,
        weightKg: 72,
      );
    final controller = services.create();
    Get.put(controller);
    unawaited(controller.load());
    return const AboutYouView();
  },
  'auth-key-empty': () => _authKey(AuthKeyPageState.empty),
  'auth-key-filled': () => _authKey(AuthKeyPageState.keyShown),
  'auth-key-from-zepp': () => _authKey(AuthKeyPageState.filledFromZepp),
  'auth-key-saving': () => _authKey(AuthKeyPageState.saving),
  'auth-key-wrong-length': () => _authKey(AuthKeyPageState.wrongLength),
  'auth-key-not-hex': () => _authKey(AuthKeyPageState.notHex),
  'auth-key-save-failed': () => _authKey(AuthKeyPageState.saveFailed),
  'bluetooth-off': () {
    Get.put(_services().bluetoothController());
    return const BluetoothView();
  },
  'bluetooth-requesting': () {
    final controller = _services().bluetoothController();
    controller.bluetoothRequesting.value = true;
    Get.put(controller);
    return const BluetoothView();
  },
  'permission-ask': () => _permission(SetupPermissionState.ask),
  'permission-ask-failed': () =>
      _permission(SetupPermissionState.ask, failed: true),
  'permission-requesting': () => _permission(SetupPermissionState.requesting),
  'permission-denied': () => _permission(SetupPermissionState.denied),
  'find-scanning': () => _find(FindStrapState.scanning, const []),
  'find-results': () =>
      _find(FindStrapState.results, const [_strap, _watch]),
  'find-only-others': () => _find(FindStrapState.noneFound, const [_watch]),
  'find-none': () => _find(FindStrapState.noneFound, const []),
  'connect-authenticating': () => _connect(ConnectState.authenticating),
  'connect-failed': () =>
      _connect(ConnectState.failed, failure: 'Strap did not answer.'),
  'connect-key-rejected': () =>
      _connect(ConnectState.failed, cause: BandFailure.keyRejected),
  'connect-connected': () => _connect(ConnectState.connected),
  'first-sync': () {
    Get.put(_services().firstSyncController());
    return const FirstSyncView();
  },
  'sync-interrupted': () {
    Get.put(SyncInterruptedController(sync: _services().sync));
    return const SyncInterruptedView();
  },
  'sync-interrupted-again': () {
    final controller = SyncInterruptedController(sync: _services().sync);
    controller.failedAgain.value = true;
    Get.put(controller);
    return const SyncInterruptedView();
  },
};

void main() {
  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue('');
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(const UserProfile());
  });
  largeTextTests(setupPages);
}
