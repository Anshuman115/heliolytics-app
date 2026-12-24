import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/logging/log_exporter.dart';
import 'package:heliolytics/core/logging/log_file_store.dart';
import 'package:heliolytics/core/logging/log_record.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/data/services/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/modules/diagnostics/controllers/diagnostics_controller.dart';
import 'package:heliolytics/modules/diagnostics/controllers/logs_controller.dart';

class MockBand extends Mock implements BandSessionService {}

class MockFind extends Mock implements FindDeviceService {}

class MockPatterns extends Mock implements VibrationPatternService {}

class MockDump extends Mock implements StrapDumpService {}

class MockAuth extends Mock implements AuthKeyStorage {}

class MockLogger extends Mock implements AppLogger {}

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
    bool linked = true,
  }) : clock = FakeClock(now ?? diagnosticsNow) {
    snapshotRx.value = BandSessionSnapshot(
      linkState: linked
          ? BandLinkState.connected
          : BandLinkState.disconnected,
    );
    when(() => band.snapshot).thenReturn(snapshotRx);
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
    when(() => find.finding).thenReturn(findingRx);
    when(() => find.failure).thenReturn(findFailureRx);
    when(() => find.start()).thenAnswer((_) async {
      findStarts++;
      findFailureRx.value = null;
      findingRx.value = true;
      await findGate?.future;
      if (findFails) {
        findingRx.value = false;
        findFailureRx.value = FindDeviceFailure.startFailed;
      }
    });
    when(() => find.stop()).thenAnswer((_) async {
      findingRx.value = false;
    });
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

  /// The strap's connection, as the session service publishes it.
  final Rx<BandSessionSnapshot> snapshotRx = const BandSessionSnapshot().obs;

  /// The Find service's live values; the stubs move them like the service.
  final RxBool findingRx = false.obs;
  final Rxn<FindDeviceFailure> findFailureRx = Rxn<FindDeviceFailure>();
  bool findFails = false;
  Completer<void>? findGate;
  int findStarts = 0;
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

/// A persisted log line as LogFileStore writes it.
String storedLine(DateTime at, String message, {String level = 'info'}) =>
    jsonEncode({
      'ts': at.toIso8601String(),
      'level': level,
      'message': message,
    });

/// One Logs fixture over a mocked logger and feed.
///
/// The default feed is one snapshot page plus a broadcast stream, so tests can
/// replace the feed for overlapping-read and stale-feed cases.
class LogsFixture {
  LogsFixture({
    List<LogRecord> entries = const [],
    bool pageFailed = false,
    Object? pageError,
  }) : pageEntries = List<LogRecord>.of(entries),
       _pageFailed = pageFailed,
       _pageError = pageError {
    when(() => logger.openLogFeed()).thenAnswer((_) => _openFeed());
    when(() => logger.exportLogs()).thenAnswer((_) {
      exportCalls++;
      final handler = exportHandler;
      return handler != null
          ? handler()
          : Future<LogExportResult>.value(
              LogExportResult(
                status: LogExportStatus.shared,
                entries: pageEntries.length,
              ),
            );
    });
    when(() => logger.clearLogs()).thenAnswer((_) {
      clearCalls++;
      final handler = clearHandler;
      if (handler != null) return handler();
      pageEntries.clear();
      return Future<void>.value();
    });
  }

  final MockLogger logger = MockLogger();
  final FakeClock clock = FakeClock(diagnosticsNow);
  final StreamController<LogRecord> updates =
      StreamController<LogRecord>.broadcast();
  final List<LogRecord> pageEntries;
  final bool _pageFailed;
  final Object? _pageError;

  int openCalls = 0;
  int exportCalls = 0;
  int clearCalls = 0;

  /// Overrides the feed for a test that needs two feeds or a held scan.
  Future<LogFeed> Function()? feedHandler;

  /// Overrides the export result.
  Future<LogExportResult> Function()? exportHandler;

  /// Overrides the durable clear.
  Future<void> Function()? clearHandler;

  LogsController build({DateTime? now}) =>
      LogsController(logger: logger, now: () => now ?? clock.now);

  Future<LogsController> loaded({DateTime? now}) async {
    final controller = build(now: now);
    Get.put(controller);
    await pump();
    return controller;
  }

  /// Adds one live event to the default feed.
  void emit(LogRecord record) => updates.add(record);

  Future<LogFeed> _openFeed() {
    openCalls++;
    final handler = feedHandler;
    if (handler != null) return handler();
    final sequences = pageEntries
        .map((record) => record.sequence)
        .whereType<int>();
    final newest = sequences.isEmpty
        ? null
        : sequences.reduce((a, b) => a > b ? a : b);
    return Future<LogFeed>.value(
      LogFeed(
        page: LogPage(
          entries: _pageFailed ? const [] : pageEntries,
          hasMore: false,
          newestSequence: newest,
          error: _pageFailed ? _pageError ?? StateError('read failed') : null,
        ),
        updates: updates.stream,
      ),
    );
  }

  Future<void> pump() async {
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> dispose() => updates.close();
}

/// One Logs fixture over the real file store and AppLogger, for storage to
/// viewer tests.
class RealLogsFixture {
  RealLogsFixture._(this.dir, this.store, this.logger);

  static Future<RealLogsFixture> create() async {
    final dir = await Directory.systemTemp.createTemp('helio_logs_viewer');
    File('${dir.path}/$logFormatMarkerName').writeAsStringSync('2');
    final store = LogFileStore(directory: dir);
    return RealLogsFixture._(dir, store, AppLogger.forTest(store: store));
  }

  final Directory dir;
  final LogFileStore store;
  final AppLogger logger;

  Future<void> append(
    DateTime at,
    String message, {
    LogLevel level = LogLevel.info,
  }) => store.append(storedLine(at, message, level: level.name));

  LogsController controller({DateTime? now}) =>
      LogsController(logger: logger, now: () => now ?? diagnosticsNow);

  AppLogger restartLogger() =>
      AppLogger.forTest(store: LogFileStore(directory: dir));

  Future<void> dispose() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
