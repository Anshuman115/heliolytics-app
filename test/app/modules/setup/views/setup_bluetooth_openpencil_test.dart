// ignore_for_file: deprecated_member_use

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/app/modules/setup/views/bluetooth_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../support/setup_test_services.dart';

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));

  screenCaptureTests('setup/bluetooth', {
    'off': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      Get.put(services.bluetoothController());
      return const BluetoothView();
    },
    'requesting': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      final controller = services.bluetoothController();
      controller.bluetoothRequesting.value = true;
      Get.put(controller);
      return const BluetoothView();
    },
    'refused': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      final controller = services.bluetoothController();
      controller.bluetoothTurnOnFailed.value = true;
      Get.put(controller);
      return const BluetoothView();
    },
    'turned-on': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      final controller = services.bluetoothController();
      when(
        () => services.band.bluetoothState(),
      ).thenAnswer((_) async => BandRadioState.ready);
      Get.put(controller);
      return const BluetoothView();
    },
  });
}
