// ignore_for_file: deprecated_member_use

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/setup/controllers/connect_controller.dart';
import 'package:heliolytics/app/modules/setup/views/connect_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../support/setup_test_services.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue('');
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(const UserProfile());
  });

  screenCaptureTests('setup/connect', {
    'connecting': () => _capture(ConnectState.connecting),
    'authenticating': () => _capture(ConnectState.authenticating),
    'retrying': () => _capture(ConnectState.retrying),
    'failed': () =>
        _capture(ConnectState.failed, failure: 'Strap did not answer.'),
    'connected': () => _capture(ConnectState.connected),
  });
}

Widget _capture(ConnectState state, {String? failure}) {
  final services = SetupTestServices()..wireScanRow();
  addTearDown(services.dispose);
  final controller = services.stagedConnect();
  controller.state.value = state;
  controller.strapName.value = 'Helio Strap ..A3F2';
  controller.battery.value = 84;
  controller.failureMessage.value = failure;
  Get.put<ConnectController>(controller);
  return const ConnectView();
}
