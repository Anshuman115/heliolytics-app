import 'dart:io';

import 'package:path_provider/path_provider.dart';

const int logFileMaxBytes = 1024 * 1024;
/// Number of rotated log files kept on disk (app-0.jsonl .. app-{N-1}.jsonl).
const int logFileCount = 5;
const String logFileDirName = 'logs';
const String logFilePrefix = 'app-';
const String logFileExtension = '.jsonl';

/// Marks a log directory whose files can no longer hold a body or a header
/// from an older build. A directory without it is purged on first use.
const String logFormatMarkerName = 'log-format-v2';

/// Persists log events as JSON-lines across [logFileCount] rotating files,
/// each capped at [logFileMaxBytes]. Every method is best-effort: disk I/O
/// failures are swallowed, never thrown, since logging must never crash
/// the app or block a caller.
class LogFileStore {
  LogFileStore({Directory? directory}) : _dir = directory;

  Directory? _dir;
  bool _formatChecked = false;
  Future<void> _pendingWrite = Future<void>.value();

  Future<Directory> _logDir() async {
    if (_dir != null) return _dir!;
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/$logFileDirName');
    if (!await dir.exists()) await dir.create(recursive: true);
    _dir = dir;
    return dir;
  }

  File _fileFor(Directory dir, int index) =>
      File('${dir.path}/$logFilePrefix$index$logFileExtension');

  File _markerFor(Directory dir) => File('${dir.path}/$logFormatMarkerName');

  /// Older builds could persist request and response bodies. The first use of
  /// a directory without [logFormatMarkerName] deletes its app log files and
  /// nothing else, then writes the marker.
  Future<void> _ensureFormat(Directory dir) async {
    if (_formatChecked) return;
    final marker = _markerFor(dir);
    if (!await marker.exists()) {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        if (name.startsWith(logFilePrefix) && name.endsWith(logFileExtension)) {
          await entity.delete();
        }
      }
      await marker.writeAsString('2', flush: true);
    }
    _formatChecked = true;
  }

  Future<void> append(String jsonLine) {
    final write = _pendingWrite.then((_) => _append(jsonLine));
    _pendingWrite = write;
    return write;
  }

  Future<void> _append(String jsonLine) async {
    try {
      final dir = await _logDir();
      await _ensureFormat(dir);
      final active = _fileFor(dir, 0);
      if (await active.exists() && await active.length() >= logFileMaxBytes) {
        await _rotate(dir);
      }
      await active.writeAsString(
        '$jsonLine\n',
        mode: FileMode.append,
        flush: false,
      );
    } catch (_) {
      // Best-effort — a disk failure must never crash the app.
    }
  }

  Future<void> _rotate(Directory dir) async {
    for (var i = logFileCount - 1; i > 0; i--) {
      final from = _fileFor(dir, i - 1);
      final to = _fileFor(dir, i);
      if (await from.exists()) {
        if (await to.exists()) await to.delete();
        await from.rename(to.path);
      }
    }
  }

  Future<List<String>> readAllLines() async {
    try {
      await _pendingWrite;
      final dir = await _logDir();
      await _ensureFormat(dir);
      final lines = <String>[];
      for (var i = logFileCount - 1; i >= 0; i--) {
        final file = _fileFor(dir, i);
        if (await file.exists()) {
          lines.addAll(await file.readAsLines());
        }
      }
      return lines;
    } catch (_) {
      // Unreadable history only means an empty log viewer, never a failure.
      return const [];
    }
  }
}
