// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/modules/setup/views/about_you_view.dart';
import 'package:heliolytics/app/modules/setup/views/welcome_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../support/setup_test_services.dart';

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));

  screenCaptureTests('setup/welcome', {
    'welcome': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      Get.put(services.create());
      return const WelcomeView();
    },
  });

  screenCaptureTests('setup/about-you', {
    'empty-back': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      final controller = services.create();
      Get.put(controller);
      unawaited(controller.load());
      return const AboutYouView();
    },
    'filled': () {
      final services = SetupTestServices()
        ..profile = UserProfile(
          name: 'Anshu Tripathy',
          birthDate: DateTime.utc(1991, 6, 14),
          sex: UserProfile.male,
          heightCm: 178,
          weightKg: 72,
        );
      addTearDown(services.dispose);
      final controller = services.create();
      Get.put(controller);
      unawaited(controller.load());
      return const AboutYouView();
    },
    'error': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      final controller = services.create();
      controller.setName('Anshu Tripathy');
      controller.setBirthDate('1991-13-40');
      controller.setSex(UserProfile.male);
      controller.setHeight('400');
      controller.setWeight('72');
      unawaited(controller.continueAboutYou());
      Get.put(controller);
      unawaited(controller.load());
      return const AboutYouView();
    },
    'error-name-weight': () {
      final services = SetupTestServices();
      addTearDown(services.dispose);
      final controller = services.create();
      controller.setName(
        'Anshu Tripathy-Ramanathan Venkatesan '
        'Anshu Tripathy-Ramanathan Venkatesan '
        'Anshu Tripathy-Ramanathan Venkatesan',
      );
      controller.setBirthDate('1991-04-12');
      controller.setSex(UserProfile.male);
      controller.setHeight('178');
      controller.setWeight('3000');
      unawaited(controller.continueAboutYou());
      Get.put(controller);
      unawaited(controller.load());
      return const AboutYouView();
    },
  });
}
