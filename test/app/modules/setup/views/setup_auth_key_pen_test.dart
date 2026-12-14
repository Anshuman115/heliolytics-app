// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/modules/setup/views/auth_key_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../support/setup_test_services.dart';

const _validKey = '4A9F22B1C0D38E7F5A162C9B44DE10F2';
const _wrongLengthKey = '4A9F22B1C0D38E7F5A162C9B44DE';
const _notHexKey = '4A9F22B1C0D38E7F5A162C9B44DEG7Z9';

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));

  screenCaptureTests('setup/auth-key', {
    'empty': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      Get.put(services.create());
      return const AuthKeyView();
    },
    'wrong-length': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      final controller = services.create();
      controller.setAuthKey(_wrongLengthKey);
      unawaited(controller.saveAuthKey());
      Get.put(controller);
      return const AuthKeyView();
    },
    'not-hex': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      final controller = services.create();
      controller.setAuthKey(_notHexKey);
      unawaited(controller.saveAuthKey());
      Get.put(controller);
      return const AuthKeyView();
    },
    'saving': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      final controller = services.create();
      controller.setAuthKey(_validKey);
      controller.authKeySaving.value = true;
      Get.put(controller);
      // The Saving button spins; Pen's frame is the still spinner.
      return Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: const AuthKeyView(),
        ),
      );
    },
    'save-failed': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      final controller = services.create();
      controller.setAuthKey(_validKey);
      controller.authKeySaveFailed.value = true;
      Get.put(controller);
      return const AuthKeyView();
    },
  });
}
