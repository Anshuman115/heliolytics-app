// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/diagnostics/controllers/diagnostics_controller.dart';
import 'package:heliolytics/app/modules/diagnostics/views/diagnostics_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../diagnostics_test_support.dart';

DateTime _syncAt(int minutesAgo) =>
    diagnosticsNow.subtract(Duration(minutes: minutesAgo));

DiagnosticsController _ready(DiagnosticsFixture fixture) {
  final controller = fixture.build();
  controller.batteryPercent.value = 84;
  controller.strapMac.value = 'AA:BB:CC:DD:EE:A3:F2';
  controller.lastSyncedAt.value = _syncAt(12);
  Get.put(controller);
  return controller;
}

Widget _page(void Function(DiagnosticsFixture) setup) {
  final fixture = DiagnosticsFixture(lastFetch: _syncAt(12));
  setup(fixture);
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: const DiagnosticsView(),
    ),
  );
}

Widget _idle() => _page((f) {
  _ready(f);
});

Widget _findConnecting() => _page((f) {
  final gate = Completer<void>();
  when(
    () => f.find.buzz(any(), onBuzzing: any(named: 'onBuzzing')),
  ).thenAnswer((_) => gate.future);
  final controller = _ready(f);
  unawaited(controller.buzzFind());
});

Widget _findBuzzing() => _page((f) {
  final controller = _ready(f);
  controller.findState.value = DiagnosticsPageState.findBuzzing;
});

Widget _findDone() => _page((f) {
  final controller = _ready(f);
  controller.findState.value = DiagnosticsPageState.findDone;
});

Widget _findError() => _page((f) {
  when(
    () => f.find.buzz(any(), onBuzzing: any(named: 'onBuzzing')),
  ).thenThrow(Exception('no reply'));
  final controller = _ready(f);
  unawaited(controller.buzzFind());
});

Widget _patternBuzzing() => _page((f) {
  final gate = Completer<void>();
  when(
    () => f.patterns.buzz(
      any(),
      slot: any(named: 'slot'),
      pattern: any(named: 'pattern'),
    ),
  ).thenAnswer((_) => gate.future);
  final controller = _ready(f);
  unawaited(controller.buzzPattern());
});

Widget _patternError() => _page((f) {
  when(
    () => f.patterns.buzz(
      any(),
      slot: any(named: 'slot'),
      pattern: any(named: 'pattern'),
    ),
  ).thenThrow(Exception('no reply'));
  final controller = _ready(f);
  unawaited(controller.buzzPattern());
});

Widget _dumpConnecting() => _page((f) {
  f.dumpGate = Completer();
  final controller = _ready(f);
  unawaited(controller.startDump());
});

Widget _dumpFetching() => _page((f) {
  f.dumpGate = Completer();
  final controller = _ready(f);
  unawaited(controller.startDump());
  f.dumpProgress!(
    progress(typesDone: 60, typesTotal: 255, bytes: 21504, code: '0x3C'),
  );
  controller.dumpLog
    ..clear()
    ..addAll([
      DumpLogLine(diagnosticsNow, 'link ready'),
      DumpLogLine(
        diagnosticsNow.add(const Duration(seconds: 1)),
        '0x3C ← 1.2 KB',
      ),
      DumpLogLine(
        diagnosticsNow.add(const Duration(seconds: 1)),
        '60/255 · 21 KB',
      ),
    ]);
});

Widget _dumpDone() => _page((f) {
  f.dumpGate = Completer()
    ..complete(dumpResult(typesRead: 214, zipBytes: 88064));
  final controller = _ready(f);
  unawaited(controller.startDump());
  controller.dumpLog
    ..clear()
    ..addAll([
      DumpLogLine(diagnosticsNow, '255/255 · 86 KB'),
      DumpLogLine(diagnosticsNow, 'saved to device'),
    ]);
});

Widget _dumpError() => _page((f) {
  final controller = _ready(f);
  when(
    () => f.dump.run(onProgress: any(named: 'onProgress')),
  ).thenAnswer((_) async => throw Exception('Link dropped at 0x3C'));
  unawaited(controller.startDump());
  controller.dumpLog
    ..clear()
    ..addAll([
      DumpLogLine(diagnosticsNow, '0x3C timeout'),
      DumpLogLine(diagnosticsNow.add(const Duration(seconds: 2)), 'link lost'),
    ]);
});

Widget _dumpPartial() => _page((f) {
  f.dumpGate = Completer()
    ..complete(
      dumpResult(
        typesRead: 182,
        zipBytes: 75776,
        stop: const DumpStop(DumpStopReason.userStopped, atType: '0x9F'),
      ),
    );
  final controller = _ready(f);
  unawaited(controller.startDump());
  controller.dumpLog
    ..clear()
    ..addAll([
      DumpLogLine(diagnosticsNow, '0x9F no reply'),
      DumpLogLine(
        diagnosticsNow.add(const Duration(seconds: 2)),
        'stopped early',
      ),
    ]);
});

void main() {
  setUpAll(() {
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(MockLink());
    registerFallbackValue(VibrationSlot.appAlerts);
    registerFallbackValue(DiagnosticsController.testPattern);
  });

  screenCaptureTests('strap/y10-diagnostics', {
    '00-idle': _idle,
    '01-find-connecting': _findConnecting,
    '02-find-buzzing': _findBuzzing,
    '03-find-done': _findDone,
    '04-find-error': _findError,
    '05-pattern-buzzing': _patternBuzzing,
    '06-pattern-error': _patternError,
    '07-dump-connecting': _dumpConnecting,
    '08-dump-fetching': _dumpFetching,
    '09-dump-done': _dumpDone,
    '10-dump-error': _dumpError,
    '11-dump-partial': _dumpPartial,
  });
}
