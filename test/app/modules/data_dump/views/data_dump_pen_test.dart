// ignore_for_file: deprecated_member_use

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/app/modules/data_dump/controllers/data_dump_controller.dart';
import 'package:heliolytics/app/modules/data_dump/views/data_dump_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../core/support/screen_harness.dart';
import '../support/data_dump_test_support.dart';

Widget _screen(
  void Function(DataDumpController controller) stage, {
  DataDumpOrigin origin = DataDumpOrigin.setup,
}) {
  final controller = DataDumpController(
    dump: MockStrapDumpService(),
    origin: origin,
  );
  stage(controller);
  Get.put(controller);
  return const DataDumpView();
}

void main() {
  screenCaptureTests('setup/data-dump', {
    '00-ready': () => _screen((_) {}),
    '01-saving': () => _screen((c) {
      c.state.value = DataDumpState.saving;
      c.progress.value = const DumpProgress(
        typesDone: 23,
        typesTotal: 48,
        bytes: 41000000,
        code: '0x07',
        page: 12,
      );
    }),
    'saved-sizes': () => _screen((c) {
      c.state.value = DataDumpState.saved;
      c.result.value = dumpResult(
        complete: 33,
        cut: ['0x07', '0x2C'],
        totalBytes: 29000000,
        zipBytes: 4100000,
        typesOffered: 35,
      );
    }),
    'stopped-sizes': () => _screen((c) {
      c.state.value = DataDumpState.stopped;
      c.stoppedBy.value = DataDumpStop.disconnected;
      c.stopAtType.value = '0x2C';
      c.result.value = dumpResult(
        complete: 23,
        totalBytes: 18000000,
        zipBytes: 2600000,
        typesOffered: 35,
        stop: const DumpStop(DumpStopReason.disconnected, atType: '0x2C'),
      );
    }),
    '04-ready-from-settings': () =>
        _screen((_) {}, origin: DataDumpOrigin.settings),
  });
}
