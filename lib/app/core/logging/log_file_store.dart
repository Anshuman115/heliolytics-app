import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/app/core/logging/log_record.dart';

const int logFileMaxBytes = 1024 * 1024;

/// Number of rotated log files kept on disk (app-0.jsonl .. app-{N-1}.jsonl).
const int logFileCount = 5;
const String logFileDirName = 'logs';
const String logFilePrefix = 'app-';
const String logFileExtension = '.jsonl';

/// Marks a log directory whose files can no longer hold a body or a header
/// from an older build. A directory without it is purged on first use.
const String logFormatMarkerName = 'log-format-v2';

/// Durable last-sequence state. Cleared logs keep this file so a sequence is
/// never reused after a clear.
const String logSequenceFileName = 'log-sequence';

/// How often the sequence state is checkpointed in addition to the log's own
/// sequence fields. A crash between checkpoints is recovered from the newest
/// retained line.
const int logSequenceCheckpoint = 50;

/// Entries per read unless a caller asks for another size.
const int defaultLogPageSize = 200;

/// The app's single log store: bounded JSON-lines files plus a durable event
/// sequence. Writes are serialized, so sequence order, file order and the
/// live stream order agree.
class LogFileStore {
  LogFileStore({Directory? directory}) : _dir = directory;

  Directory? _dir;
  bool _formatChecked = false;
  bool _sequenceLoaded = false;
  int _nextSequence = 1;
  Future<void> _pendingWrite = Future<void>.value();
  final StreamController<LogRecord> _records =
      StreamController<LogRecord>.broadcast();

  /// Durable events in write order. Only successful writes are emitted.
  Stream<LogRecord> get records => _records.stream;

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

  File _sequenceFile(Directory dir) => File('${dir.path}/$logSequenceFileName');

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

  /// Waits for writes already queued, so readers see a settled store.
  Future<void> flush() => _pendingWrite;

  /// Appends one JSON line, assigning a durable sequence when the line is a
  /// valid event. Kept for callers that build their own JSON. Malformed lines
  /// are written unchanged, as before, and do not produce a live event.
  Future<void> append(String jsonLine) {
    final write = _pendingWrite.then((_) => _append(jsonLine));
    _pendingWrite = write;
    return write;
  }

  /// Writes one event with a durable sequence and emits it to [records] after
  /// the line reaches disk.
  Future<void> write({
    required DateTime at,
    required LogLevel? level,
    required String message,
  }) {
    final write = _pendingWrite.then(
      (_) => _writeEvent(at: at, level: level, message: message),
    );
    _pendingWrite = write;
    return write;
  }

  Future<void> _append(String jsonLine) async {
    try {
      final dir = await _logDir();
      await _ensureFormat(dir);
      await _ensureSequence(dir);
      final decoded = _decodeObject(jsonLine);
      LogRecord? record;
      var line = jsonLine;
      if (decoded != null) {
        record = LogRecord.tryParse(jsonLine);
        if (record != null) {
          var sequence = record.sequence;
          if (sequence == null) {
            sequence = _nextSequence++;
            decoded['seq'] = sequence;
            line = jsonEncode(decoded);
            record = LogRecord(
              at: record.at,
              message: record.message,
              level: record.level,
              sequence: sequence,
            );
          } else if (sequence >= _nextSequence) {
            _nextSequence = sequence + 1;
          }
        }
      }
      final wrote = await _writeLine(dir, line);
      if (!wrote || record?.sequence == null) return;
      _records.add(record!);
      await _sequenceCheckpoint(dir);
    } catch (_) {
      // Best-effort — a disk failure must never crash the app.
    }
  }

  Future<void> _writeEvent({
    required DateTime at,
    required LogLevel? level,
    required String message,
  }) async {
    try {
      final dir = await _logDir();
      await _ensureFormat(dir);
      await _ensureSequence(dir);
      final sequence = _nextSequence++;
      final line = jsonEncode({
        'seq': sequence,
        'ts': at.toUtc().toIso8601String(),
        'level': level?.name ?? 'info',
        'message': message,
      });
      final wrote = await _writeLine(dir, line);
      if (!wrote) return;
      _records.add(
        LogRecord(at: at, message: message, level: level, sequence: sequence),
      );
      await _sequenceCheckpoint(dir);
    } catch (_) {
      // Best-effort.
    }
  }

  Map<String, dynamic>? _decodeObject(String line) {
    try {
      final decoded = jsonDecode(line);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> _writeLine(Directory dir, String line) async {
    try {
      final active = _fileFor(dir, 0);
      if (await active.exists() && await active.length() >= logFileMaxBytes) {
        await _rotate(dir);
      }
      await active.writeAsString(
        '$line\n',
        mode: FileMode.append,
        flush: false,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _rotate(Directory dir) async {
    for (var i = logFileCount - 1; i > 0; i--) {
      try {
        final from = _fileFor(dir, i - 1);
        final to = _fileFor(dir, i);
        if (!await from.exists()) continue;
        if (await to.exists()) await to.delete();
        await from.rename(to.path);
      } catch (_) {
        // A file held open by a reader keeps its place; the next append tries
        // again. Rotation never blocks logging.
      }
    }
  }

  Future<void> _ensureSequence(Directory dir) async {
    if (_sequenceLoaded) return;
    var next = 1;
    try {
      final file = _sequenceFile(dir);
      if (await file.exists()) {
        final value = int.tryParse((await file.readAsString()).trim());
        if (value != null && value >= 0) next = value + 1;
      }
    } catch (_) {
      // A damaged checkpoint falls back to the newest retained line.
    }
    try {
      final max = await _maxStoredSequence(dir);
      if (max != null && max + 1 > next) next = max + 1;
    } catch (_) {
      // Unreadable history leaves the sequence at the checkpoint's value.
    }
    _nextSequence = next;
    _sequenceLoaded = true;
  }

  /// The newest sequence in the active file, read from its end. Rotation only happens when the
  /// next line is written, so the active file holds the newest line; older
  /// files are never read.
  Future<int?> _maxStoredSequence(Directory dir) async {
    final bytes = await _readBytesSafe(_fileFor(dir, 0));
    int? max;
    for (final line in _reversedLines(bytes)) {
      final sequence = LogRecord.tryParse(line)?.sequence;
      if (sequence == null) continue;
      if (max == null || sequence > max) max = sequence;
    }
    return max;
  }

  Future<void> _sequenceCheckpoint(Directory dir) async {
    if (_nextSequence % logSequenceCheckpoint != 0) return;
    await _writeSequenceState(dir);
  }

  Future<bool> _writeSequenceState(Directory dir) async {
    try {
      await _sequenceFile(
        dir,
      ).writeAsString('${_nextSequence - 1}', flush: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// The raw stored lines, oldest first, including malformed lines. Kept for
  /// callers that parse themselves; [page] validates and pages.
  Future<List<String>> readAllLines() async {
    try {
      await _pendingWrite;
      final dir = await _logDir();
      await _ensureFormat(dir);
      final lines = <String>[];
      for (var i = logFileCount - 1; i >= 0; i--) {
        final bytes = await _readBytesSafe(_fileFor(dir, i));
        if (bytes.isEmpty) continue;
        lines.addAll(
          const LineSplitter().convert(
            utf8.decode(bytes, allowMalformed: true),
          ),
        );
      }
      return lines;
    } catch (_) {
      return const [];
    }
  }

  /// A newest-first valid-entry page. The scan stops once the requested page
  /// and one look-ahead entry are seen; it does not parse or sort the whole
  /// retained history. A read failure returns an error page, never an empty
  /// success.
  Future<LogPage> page({
    int offset = 0,
    int? limit = defaultLogPageSize,
  }) async {
    final safeOffset = offset < 0 ? 0 : offset;
    final safeLimit = limit != null && limit < 0 ? 0 : limit;
    try {
      await _pendingWrite;
      final dir = await _logDir();
      await _ensureFormat(dir);
      final entries = <LogRecord>[];
      var index = 0;
      var hasMore = false;
      int? newestSequence;

      outer:
      for (var i = 0; i < logFileCount; i++) {
        final bytes = await _readBytes(_fileFor(dir, i));
        for (final line in _reversedLines(bytes)) {
          final record = LogRecord.tryParse(line);
          if (record == null) continue;
          final sequence = record.sequence;
          if (sequence != null &&
              (newestSequence == null || sequence > newestSequence)) {
            newestSequence = sequence;
          }
          if (index < safeOffset) {
            index++;
            continue;
          }
          if (safeLimit != null && entries.length >= safeLimit) {
            hasMore = true;
            break outer;
          }
          entries.add(record);
          index++;
        }
      }
      return LogPage(
        entries: entries,
        hasMore: hasMore,
        newestSequence: newestSequence,
      );
    } catch (error) {
      return LogPage(entries: const [], hasMore: false, error: error);
    }
  }

  /// Deletes every retained app log file after writes already queued. The
  /// durable sequence is checkpointed first. Returns false when a file or the
  /// sequence state cannot be written or removed, so the caller keeps its
  /// entries and retries.
  Future<bool> clear() {
    final clear = _pendingWrite.then((_) => _clear());
    _pendingWrite = clear;
    return clear;
  }

  Future<bool> _clear() async {
    try {
      final dir = await _logDir();
      await _ensureFormat(dir);
      await _ensureSequence(dir);
      if (!await _writeSequenceState(dir)) return false;
      var cleared = true;
      for (var i = 0; i < logFileCount; i++) {
        final file = _fileFor(dir, i);
        try {
          if (await file.exists()) await file.delete();
        } catch (_) {
          cleared = false;
        }
      }
      return cleared;
    } catch (_) {
      return false;
    }
  }

  Future<List<int>> _readBytes(File file) async {
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return const [];
    if (type != FileSystemEntityType.file) {
      throw FileSystemException('Log file is not readable', file.path);
    }
    return file.readAsBytes();
  }

  Future<List<int>> _readBytesSafe(File file) async {
    try {
      return await _readBytes(file);
    } catch (_) {
      return const [];
    }
  }

  /// Decodes lines from the end of [bytes] without splitting the whole file.
  Iterable<String> _reversedLines(List<int> bytes) sync* {
    var end = bytes.length;
    while (end > 0) {
      var start = end - 1;
      while (start >= 0 && bytes[start] != 0x0A) {
        start--;
      }
      final lineStart = start + 1;
      var lineEnd = end;
      if (lineEnd > lineStart && bytes[lineEnd - 1] == 0x0D) lineEnd--;
      if (lineEnd > lineStart) {
        yield utf8.decode(
          bytes.sublist(lineStart, lineEnd),
          allowMalformed: true,
        );
      }
      end = start;
    }
  }
}
