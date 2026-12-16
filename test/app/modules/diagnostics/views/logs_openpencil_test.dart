// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/app/modules/diagnostics/controllers/logs_controller.dart';
import 'package:heliolytics/app/modules/diagnostics/views/logs_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../diagnostics_test_support.dart';

Widget _page(Future<LogsController> Function(LogsFixture) setup) {
  // Chronological, as Talker history is: oldest first. The IST wall
  // clock times are the ones OpenPencil draws.
  DateTime atIst(int hour, int minute) => DateTime.utc(
    2026,
    12,
    13,
    hour,
    minute,
  ).subtract(const Duration(hours: 5, minutes: 30));
  final fixture = LogsFixture(
    history: [
      logData(atIst(10, 54), '[dump] share saved', LogLevel.info),
      logData(atIst(11, 12), '[auth] auth ok', LogLevel.info),
      logData(atIst(11, 40), '[ble] ble drop', LogLevel.warning),
      logData(atIst(11, 58), '[sync] sync 12m', LogLevel.info),
      logData(atIst(12, 3), '[link] link ready', LogLevel.info),
      logData(atIst(12, 4), '[pattern] pattern no reply', LogLevel.error),
      logData(atIst(12, 4), '[pattern] pattern sent', LogLevel.info),
      logData(atIst(12, 6), '[dump] dump finished', LogLevel.info),
    ],
  );
  return FutureBuilder<LogsController>(
    future: setup(fixture),
    builder: (context, snapshot) {
      final controller = snapshot.data;
      if (controller == null) return const SizedBox.shrink();
      return const LogsView();
    },
  );
}

void main() {
  screenCaptureTests('strap/y11-logs', {
    '00-empty': () => _page((f) async {
      final controller = LogsFixture().build();
      Get.put(controller);
      await controller.load();
      return controller;
    }),
    '01-populated': () => _page((f) async {
      final controller = f.build();
      Get.put(controller);
      await controller.load();
      return controller;
    }),
  });
}
