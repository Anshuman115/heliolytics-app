// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/app/core/logging/log_exporter.dart';
import 'package:heliolytics/app/core/logging/log_record.dart';
import 'package:heliolytics/app/modules/diagnostics/controllers/logs_controller.dart';
import 'package:heliolytics/app/modules/diagnostics/views/logs_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../diagnostics_test_support.dart';

DateTime _ist(int month, int day, int hour, int minute) => DateTime.utc(
  2026,
  month,
  day,
  hour,
  minute,
).subtract(const Duration(hours: 5, minutes: 30));

LogRecord _record(
  DateTime at,
  String message, {
  LogLevel level = LogLevel.info,
  required int sequence,
}) => LogRecord(at: at, message: message, level: level, sequence: sequence);

List<LogRecord> _today() => _pad([
  _record(_ist(12, 13, 12, 6), '[dump] dump finished', sequence: 1284),
  _record(_ist(12, 13, 12, 4), '[pattern] pattern sent', sequence: 1283),
  _record(
    _ist(12, 13, 12, 4),
    '[pattern] pattern no reply',
    level: LogLevel.error,
    sequence: 1282,
  ),
  _record(_ist(12, 13, 12, 3), '[link] link ready', sequence: 1281),
  _record(_ist(12, 13, 11, 58), '[sync] sync 12m', sequence: 1280),
  _record(
    _ist(12, 13, 11, 40),
    '[ble] ble drop',
    level: LogLevel.warning,
    sequence: 1279,
  ),
  _record(_ist(12, 13, 11, 12), '[auth] auth ok', sequence: 1278),
  _record(_ist(12, 13, 10, 54), '[dump] share saved', sequence: 1277),
], _ist(12, 13, 10, 54));

List<LogRecord> _history() => _pad([
  _record(
    _ist(11, 30, 12, 6),
    '[dump] Workouts · 43 pages\n3.38 MB read in 163 s',
    sequence: 1284,
  ),
  _record(_ist(11, 30, 12, 4), '[pattern] pattern sent', sequence: 1283),
  _record(
    _ist(11, 30, 12, 4),
    '[pattern] pattern no reply',
    level: LogLevel.error,
    sequence: 1282,
  ),
  _record(_ist(11, 30, 12, 3), '[link] link ready', sequence: 1281),
  _record(_ist(11, 30, 11, 58), '[sync] sync 12m', sequence: 1280),
  _record(
    _ist(11, 29, 11, 40),
    '[ble] ble drop',
    level: LogLevel.warning,
    sequence: 1279,
  ),
  _record(_ist(11, 29, 11, 12), '[auth] auth ok', sequence: 1278),
  _record(_ist(11, 29, 10, 54), '[dump] share saved', sequence: 1277),
], _ist(11, 29, 10, 54));

List<LogRecord> _pad(List<LogRecord> top, DateTime olderAnchor) {
  final all = List<LogRecord>.of(top);
  for (var i = top.length; i < 1284; i++) {
    all.add(
      _record(
        olderAnchor.subtract(Duration(seconds: i - top.length + 1)),
        'older event $i',
        sequence: 1284 - i,
      ),
    );
  }
  return all;
}

Widget _page(LogsFixture fixture, {bool failExport = false}) {
  return FutureBuilder<LogsController>(
    future: () async {
      final controller = fixture.build();
      Get.put(controller);
      await controller.load();
      if (failExport) {
        fixture.exportHandler = () async => LogExportResult(
          status: LogExportStatus.failed,
          entries: fixture.pageEntries.length,
          error: StateError('share'),
        );
        await controller.export();
      }
      return controller;
    }(),
    builder: (context, snapshot) {
      if (snapshot.data == null) return const SizedBox.shrink();
      return const LogsView();
    },
  );
}

void main() {
  screenCaptureTests('strap/y11-logs', {
    '00-empty': () => _page(LogsFixture()),
    '01-populated': () => _page(LogsFixture(entries: _today())),
    '02-retained-history': () => _page(LogsFixture(entries: _history())),
    '03-export-failed': () =>
        _page(LogsFixture(entries: _history()), failExport: true),
  });
}
