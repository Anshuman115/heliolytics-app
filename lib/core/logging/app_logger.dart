import 'dart:async';
import 'dart:developer' as dev;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:talker/talker.dart';
import 'package:talker_dio_logger/talker_dio_logger.dart';

import 'package:heliolytics/core/logging/log_exporter.dart';
import 'package:heliolytics/core/logging/log_file_store.dart';
import 'package:heliolytics/core/logging/log_record.dart';

/// Live Talker history depth. The durable store keeps the full retained
/// window; the Logs viewer reads that store through [openLogFeed].
const int liveLogHistoryLimit = 2000;

const _hiddenHeaders = {
  'X-Heliolytics-Auth',
  'X-Heliolytics-Content-SHA256',
  'Authorization',
  'Cookie',
  'api_key',
};

/// The `extra` flag of a request whose body holds a key or a sign-in code.
/// Talker keeps every request it logs, body included, in memory, so these
/// never reach it.
const String secretRequestExtra = 'heliolytics_secret';

bool _mayLog(RequestOptions options) =>
    options.extra[secretRequestExtra] != true;

bool _mayLogResponse(Response<dynamic> response) =>
    _mayLog(response.requestOptions);

bool _mayLogError(DioException error) => _mayLog(error.requestOptions);

/// Process-wide logging: logcat via [log], HTTP via Talker on
/// [httpLogInterceptor], and one durable store (see [LogFileStore]) that
/// survives restarts. The store is the only historical source; Talker's
/// in-memory history holds this session only.
class AppLogger {
  AppLogger._({LogFileStore? store, bool installErrorHandlers = true})
    : _store = store ?? LogFileStore() {
    _talker = Talker(
      settings: TalkerSettings(
        enabled: true,
        useConsoleLogs: !kReleaseMode,
        maxHistoryItems: liveLogHistoryLimit,
      ),
      observer: _PersistingObserver(_store),
    );
    if (!installErrorHandlers) return;
    FlutterError.onError = (details) {
      _talker.handle(
        details.exception,
        details.stack ?? StackTrace.current,
        'flutter_error',
      );
      onUncaught?.call(details.exception, details.stack);
      log(details.exceptionAsString(), tag: 'flutter_error');
      FlutterError.presentError(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      _talker.handle(error, stack, 'platform_error');
      onUncaught?.call(error, stack);
      log('$error\n$stack', tag: 'platform_error');
      return true;
    };
  }

  /// A logger over [store] without installing the process-wide Flutter error
  /// handlers. Used by storage and viewer tests.
  @visibleForTesting
  AppLogger.forTest({required LogFileStore store})
    : this._(store: store, installErrorHandlers: false);

  static final AppLogger instance = AppLogger._();

  final LogFileStore _store;
  late final Talker _talker;

  /// Also told of every error nothing caught.
  void Function(Object error, StackTrace? stack)? onUncaught;

  /// Exposed for the App Logs settings screen and existing callers.
  Talker get talker => _talker;

  /// Opens the Logs viewer over the single durable store.
  ///
  /// [LogFeed.page] is one newest-first scan of all retained entries (the
  /// store is bounded) and carries the live cursor. [LogFeed.updates] then
  /// carries only durable events after that cursor, in sequence order. The
  /// same event is never in both, identical valid events are both delivered,
  /// and no later durable event is dropped.
  Future<LogFeed> openLogFeed() async {
    final buffered = <LogRecord>[];
    var ready = false;
    var cancelled = false;
    var lastSequence = 0;
    late final StreamController<LogRecord> controller;
    late final StreamSubscription<LogRecord> subscription;

    controller = StreamController<LogRecord>(
      onCancel: () {
        cancelled = true;
        subscription.cancel();
      },
    );
    subscription = _store.records.listen((record) {
      if (cancelled) return;
      final sequence = record.sequence;
      if (sequence == null) return;
      if (!ready) {
        buffered.add(record);
        return;
      }
      if (sequence <= lastSequence) return;
      lastSequence = sequence;
      controller.add(record);
    });

    final LogPage page;
    try {
      page = await _store.page(offset: 0, limit: null);
    } catch (error, stack) {
      unawaited(subscription.cancel());
      Error.throwWithStackTrace(error, stack);
    }
    lastSequence = page.newestSequence ?? 0;
    ready = true;
    buffered.sort((a, b) => (a.sequence ?? 0).compareTo(b.sequence ?? 0));
    for (final record in buffered) {
      if (cancelled) break;
      final sequence = record.sequence;
      if (sequence == null || sequence <= lastSequence) continue;
      lastSequence = sequence;
      controller.add(record);
    }
    return LogFeed(page: page, updates: controller.stream);
  }

  /// The raw persisted log lines, oldest first. Kept for callers that parse
  /// themselves; the viewer uses [openLogFeed].

  /// Deletes the stored history first, then the live history. Throws when a
  /// file could not be removed so the viewer keeps its rows and can retry.
  Future<void> clearLogs() async {
    final cleared = await _store.clear();
    if (!cleared) throw const LogClearException();
    _talker.cleanHistory();
  }

  /// Writes every retained entry to a sanitized file and opens the share
  /// sheet. A failed store read fails closed and never opens the sheet.
  Future<LogExportResult> exportLogs() => LogExporter(store: _store).export();

  /// Visible in Android Studio / `adb logcat -s Heliolytics` and Talker console.
  void log(String message, {String tag = 'Heliolytics', Object? error}) {
    dev.log(message, name: tag, error: error);
    if (error != null) {
      _talker.error('[$tag] $message', error);
    } else {
      _talker.info('[$tag] $message');
    }
  }

  /// The settings every HTTP log uses: bodies and headers are never logged,
  /// in any build, so private write bodies and health values never enter the
  /// Talker history that gets persisted to disk. Method, URL, status and
  /// timing still log.
  @visibleForTesting
  static const TalkerDioLoggerSettings httpLogSettings =
      TalkerDioLoggerSettings(
        printRequestData: false,
        printResponseData: false,
        printErrorData: false,
        printRequestHeaders: false,
        printResponseHeaders: false,
        printErrorHeaders: false,
        printResponseMessage: true,
        printResponseTime: true,
        hiddenHeaders: _hiddenHeaders,
        requestFilter: _mayLog,
        responseFilter: _mayLogResponse,
        errorFilter: _mayLogError,
      );

  /// Interceptor that logs HTTP calls into [talker]; attach it to a Dio.
  Interceptor get httpLogInterceptor =>
      TalkerDioLogger(talker: _talker, settings: httpLogSettings);
}

/// Thrown when [AppLogger.clearLogs] could not remove every stored file.
class LogClearException implements Exception {
  const LogClearException();

  @override
  String toString() => 'The stored logs could not be cleared';
}

/// The longest message the store receives. Longer events keep their first
/// [persistedLogMessageMaxChars] characters and a marker.
const int persistedLogMessageMaxChars = 2000;

/// [message] as it is persisted: uncut when short, otherwise its first
/// [persistedLogMessageMaxChars] characters plus ` [truncated]`.
@visibleForTesting
String persistedLogMessage(String message) =>
    message.length <= persistedLogMessageMaxChars
    ? message
    : '${message.substring(0, persistedLogMessageMaxChars)} [truncated]';

/// The persisted form of an HTTP log: the `[http-<kind>] [METHOD] <url>` line
/// plus `Status:` and `Time:` when Talker's Dio logger wrote them, and nothing
/// else (no response message, error text, headers or bodies). Null for any
/// other event, which persists its own message.
@visibleForTesting
String? persistedHttpMessage(TalkerData log) {
  final key = log.key;
  if (key != TalkerKey.httpRequest &&
      key != TalkerKey.httpResponse &&
      key != TalkerKey.httpError) {
    return null;
  }
  final lines = log.generateTextMessage().split('\n');
  return [
    lines.first,
    for (final line in lines.skip(1))
      if (line.startsWith('Status: ') || line.startsWith('Time: ')) line,
  ].join('\n');
}

/// Writes every Talker event to the durable store, best-effort. The store
/// emits it to the viewer stream only after a successful write.
class _PersistingObserver extends TalkerObserver {
  _PersistingObserver(this.store);

  final LogFileStore store;

  @override
  void onLog(TalkerData log) {
    final message = persistedLogMessage(
      persistedHttpMessage(log) ?? log.message ?? '',
    );
    if (message.isEmpty) return;
    store.write(at: log.time, level: log.logLevel, message: message);
  }
}
