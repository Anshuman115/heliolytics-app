// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Closes every page and opens [route].
///
/// GetX 4.7.3 closes the new controllers and keeps the old ones when a page
/// replaces an open copy of itself, as Home does after a new sign-in. The old
/// pages are therefore gone before [route] opens.
Future<void> replaceAllPages(String route) async {
  unawaited(
    Get.offAll<void>(
      () => const Scaffold(),
      transition: Transition.noTransition,
      duration: Duration.zero,
    ),
  );
  await WidgetsBinding.instance.endOfFrame;
  await WidgetsBinding.instance.endOfFrame;
  unawaited(Get.offAllNamed<void>(route));
}
