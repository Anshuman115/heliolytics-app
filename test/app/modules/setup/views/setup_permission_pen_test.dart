// ignore_for_file: deprecated_member_use

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/setup/controllers/permission_controller.dart';
import 'package:heliolytics/app/modules/setup/views/permission_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../support/setup_test_services.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue('');
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(const UserProfile());
  });

  screenCaptureTests('setup/permission', {
    'ask': () => _capture(SetupPermissionState.ask),
    'requesting': () => _capture(SetupPermissionState.requesting),
    'granted': () => _capture(SetupPermissionState.granted),
    'denied': () => _capture(SetupPermissionState.denied),
  });
}

Widget _capture(SetupPermissionState state) {
  final services = SetupTestServices();
  addTearDown(services.dispose);
  final controller = services.stagedPermission();
  controller.state.value = state;
  Get.put<PermissionController>(controller);
  return const PermissionView();
}
