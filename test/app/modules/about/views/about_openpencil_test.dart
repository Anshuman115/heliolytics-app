// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/modules/about/views/about_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../about_test_support.dart';

Widget _page() {
  final fixture = AboutFixture();
  final controller = fixture.build();
  controller.strapName.value = 'Helio Band';
  Get.put(controller);
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: const AboutView(),
    ),
  );
}

void main() {
  screenCaptureTests('strap/y12-about', {'00-about': _page});
}
