// ignore_for_file: deprecated_member_use

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/modules/setup/views/first_sync_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../support/setup_test_services.dart';

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));
  screenCaptureTests('setup/first-sync', {
    'ready-back': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      Get.put(services.firstSyncController());
      return const FirstSyncView();
    },
    'ready-dump-option': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      Get.put(services.firstSyncController());
      return const FirstSyncView();
    },
    'starting': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      final controller = services.firstSyncController();
      controller.starting.value = true;
      Get.put(controller);
      return const FirstSyncView();
    },
  });
}
