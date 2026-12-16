// ignore_for_file: deprecated_member_use

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/setup/controllers/find_strap_controller.dart';
import 'package:heliolytics/app/modules/setup/views/find_strap_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../support/setup_test_services.dart';

const _devices = [
  ScanDevice(
    id: 'AA:BB:CC:DD:A3:F2',
    name: 'Helio Strap ..A3F2',
    rssi: -48,
    isStrap: true,
    near: true,
  ),
  ScanDevice(
    id: 'AA:BB:CC:DD:EE:02',
    name: 'Mi Band 7',
    rssi: -82,
    isStrap: false,
    near: false,
  ),
  ScanDevice(
    id: 'AA:BB:CC:DD:EE:04',
    name: 'Galaxy Watch',
    rssi: -91,
    isStrap: false,
    near: false,
  ),
];

void main() {
  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue('');
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(const UserProfile());
  });

  screenCaptureTests('setup/find-strap', {
    'scanning': () => _capture(FindStrapState.scanning),
    'scanning-again': () => _capture(
      FindStrapState.scanningAgain,
      devices: _devices.take(2).toList(),
    ),
    'results-back': () => _capture(FindStrapState.results, devices: _devices),
    'none-found': () => _capture(FindStrapState.noneFound),
    'scan-failed': () => _capture(FindStrapState.scanFailed),
  });
}

Widget _capture(FindStrapState state, {List<ScanDevice> devices = const []}) {
  final services = SetupTestServices()..wireScanRow();
  addTearDown(services.dispose);
  final controller = services.stagedFindStrap();
  controller.state.value = state;
  controller.devices.assignAll(devices);
  Get.put<FindStrapController>(controller);
  // The capture is the static OpenPencil frame, not a moment of the ripple.
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: const FindStrapView(),
    ),
  );
}
