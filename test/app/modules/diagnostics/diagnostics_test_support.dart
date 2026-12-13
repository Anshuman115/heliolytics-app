import 'dart:async';
import 'dart:convert';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/app/data/services/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/app/modules/diagnostics/controllers/diagnostics_controller.dart';
import 'package:heliolytics/app/modules/diagnostics/controllers/logs_controller.dart';

class MockBand extends Mock implements BandSessionService {}

class MockFind extends Mock implements FindDeviceService {}

class MockPatterns extends Mock implements VibrationPatternService {}

class MockDump extends Mock implements StrapDumpService {}

class MockAuth extends Mock implements AuthKeyStorage {}

class MockLogger extends Mock implements AppLogger {}

class MockTalker extends Mock implements Talker {}

class MockLink extends Mock implements BandLink {}

/// 09:30 IST on 13 December 2026.
final DateTime diagnosticsNow = DateTime.utc(2026, 12, 13, 4);

/// A hand-moved clock for tests.
class FakeClock {
  FakeClock(this.now);

  DateTime now;

  DateTime call() => now;

  void advance(Duration by) => now = now.add(by);
}

DumpProgress progress({
  int typesDone = 0,
  int typesTotal = 0,
  int bytes = 0,
  String? code,
  int page = 0,
}) => DumpProgress(
  typesDone: typesDone,
  typesTotal: typesTotal,
  bytes: bytes,
  code: code,
  page: page,
);

DumpResult dumpResult({
  int typesRead = 2,
  int? typesOffered,
  int zipBytes = 1024,
  DumpStop? stop,
}) => DumpResult(
  zipPath: '/tmp/dump.zip',
  startedAt: diagnosticsNow,
  endedAt: diagnosticsNow.add(const Duration(minutes: 1)),
  types: [
    for (var i = 0; i < typesRead; i++)
      DumpTypeRecord(
        code: '0x${(i + 1).toRadixString(16).padLeft(2, '0')}',
        label: 'type $i',
        outcome: DumpTypeOutcome.complete,
        bytes: 10,
      ),
  ],
  totalBytes: 2048,
  zipBytes: zipBytes,
  typesOffered: typesOffered,
  stop: stop,
);

/// One Diagnostics fixture: mocked services, live values and the controller
/// under test.
class DiagnosticsFixture {
  DiagnosticsFixture({
    DateTime? now,
    int? battery = 84,
    String? mac = 'AA:BB:CC:DD:EE:A3:F2',
    DateTime? lastFetch,
  }) : clock = FakeClock(now ?? diagnosticsNow) {
    when(() => auth.readBattery()).thenAnswer((_) async => battery);
    when(() => auth.readMac()).thenAnswer((_) async => mac);
    when(() => auth.readLastFetchAt()).thenAnswer((_) async => lastFetch);
    when(() => band.withLink<void>(any(), any())).thenAnswer((
      invocation,
    ) async {
      final body =
          invocation.positionalArguments[1] as Future<void> Function(BandLink);
      await body(link);
    });
    when(() => find.buzz(any(), onBuzzing: any(named: 'onBuzzing'))).thenAnswer(
      (invocation) async {
        final onBuzzing =
            invocation.namedArguments[#onBuzzing] as void Function();
        onBuzzing();
      },
    );
    when(
      () => patterns.buzz(
        any(),
        slot: any(named: 'slot'),
        pattern: any(named: 'pattern'),
      ),
    ).thenAnswer((_) async {});
  }

  final MockBand band = MockBand();
  final MockFind find = MockFind();
  final MockPatterns patterns = MockPatterns();
  final MockDump dump = MockDump();
  final MockAuth auth = MockAuth();
  final MockLink link = MockLink();
  final FakeClock clock;

  /// Gate the dump's run so a test can hold it open.
  Completer<DumpResult>? dumpGate;

  /// The onProgress the controller passed to the dump, once it ran.
  void Function(DumpProgress)? dumpProgress;

  DiagnosticsController build() {
    when(() => dump.run(onProgress: any(named: 'onProgress'))).thenAnswer((
      invocation,
    ) {
      dumpProgress =
          invocation.namedArguments[#onProgress]
              as void Function(DumpProgress)?;
      final gate = dumpGate;
      return gate == null ? Future.value(dumpResult()) : gate.future;
    });
    when(() => dump.stop()).thenReturn(null);
    return DiagnosticsController(
      band: band,
      find: find,
      patterns: patterns,
      dump: dump,
      auth: auth,
      now: clock.call,
    );
  }

  /// Builds the controller and puts it in GetX, then lets onInit's reads run.
  Future<DiagnosticsController> loaded() async {
    final controller = build();
    Get.put(controller);
    await pump();
    return controller;
  }

  Future<void> pump() => Future<void>.delayed(Duration.zero);
}

TalkerData logData(DateTime at, String message, LogLevel level) =>
    TalkerLog(message, logLevel: level, time: at);

/// One Logs fixture: a mocked logger with a talker history and stored lines.
class LogsFixture {
  LogsFixture({
    List<TalkerData> history = const [],
    List<String> lines = const [],
  }) : clock = FakeClock(diagnosticsNow) {
    when(() => logger.talker).thenReturn(talker);
    when(() => talker.history).thenReturn(history);
    when(() => logger.readAllLines()).thenAnswer((_) async => lines);
    when(() => talker.cleanHistory()).thenReturn(null);
  }

  final MockLogger logger = MockLogger();
  final MockTalker talker = MockTalker();
  final FakeClock clock;

  LogsController build() => LogsController(logger: logger, now: clock.call);

  Future<LogsController> loaded() async {
    final controller = build();
    Get.put(controller);
    await pump();
    return controller;
  }

  Future<void> pump() => Future<void>.delayed(Duration.zero);
}

/// A persisted log line as LogFileStore writes it.
String storedLine(DateTime at, String message, {String level = 'info'}) =>
    jsonEncode({
      'ts': at.toIso8601String(),
      'level': level,
      'message': message,
    });
