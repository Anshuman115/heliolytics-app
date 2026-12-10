// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/modules/stress/controllers/stress_controller.dart';

/// Day details › Stress.
class StressView extends GetView<StressController> {
  const StressView({super.key});

  @override
  Widget build(BuildContext context) =>
      Center(child: Text(controller.pageState.name));
}
