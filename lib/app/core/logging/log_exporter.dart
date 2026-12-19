import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:heliolytics/app/core/logging/log_file_store.dart';
import 'package:heliolytics/app/core/logging/log_summary.dart';

/// How the Logs export ended.
enum LogExportStatus {
  /// The share sheet completed (the user may have shared or the platform
  /// could not report the chosen target).
  shared,

  /// The user closed the sheet without sharing.
  cancelled,

  /// The file could not be written or the sheet could not open.
  failed,
}

/// The outcome of [LogExporter.export]. History is never changed by an export.
class LogExportResult {
  const LogExportResult({
    required this.status,
    required this.entries,
    this.error,
  });

  final LogExportStatus status;
  final int entries;

  /// The failure, when [status] is [LogExportStatus.failed].
  final Object? error;

  bool get shared => status == LogExportStatus.shared;
  bool get cancelled => status == LogExportStatus.cancelled;
  bool get failed => status == LogExportStatus.failed;
}

/// Writes every retained log entry to a sanitized text file and opens the
/// share sheet. A cancelled or failed share removes its temporary file and
/// leaves the stored history intact, so the caller can retry.
class LogExporter {
  LogExporter({
    required LogFileStore store,
    Future<ShareResult> Function(ShareParams params)? share,
    Future<Directory> Function()? temporaryDirectory,
    DateTime Function()? now,
  }) : _store = store,
       _share = share ?? SharePlus.instance.share,
       _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory,
       _now = now ?? DateTime.now;

  final LogFileStore _store;
  final Future<ShareResult> Function(ShareParams params) _share;
  final Future<Directory> Function() _temporaryDirectory;
  final DateTime Function() _now;

  Future<LogExportResult> export() async {
    var count = 0;
    File? file;
    var keepFile = false;
    try {
      final page = await _store.page(offset: 0, limit: null);
      if (page.error != null) {
        return LogExportResult(
          status: LogExportStatus.failed,
          entries: 0,
          error: page.error,
        );
      }
      count = page.entries.length;
      final at = _now();
      final dir = await _temporaryDirectory();
      if (!await dir.exists()) await dir.create(recursive: true);
      await _removeOldExports(dir);
      file = File('${dir.path}/${_fileName(at)}');
      await file.writeAsString(
        buildLogExportText(page.entries, exportedAt: at),
        flush: true,
      );
      final result = await _share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'text/plain')],
          subject: 'Heliolytics logs',
        ),
      );
      final cancelled = result.status == ShareResultStatus.dismissed;
      keepFile = !cancelled;
      return LogExportResult(
        status: cancelled ? LogExportStatus.cancelled : LogExportStatus.shared,
        entries: count,
      );
    } catch (error) {
      return LogExportResult(
        status: LogExportStatus.failed,
        entries: count,
        error: error,
      );
    } finally {
      if (file != null && !keepFile) {
        try {
          if (await file.exists()) await file.delete();
        } catch (_) {
          // A temporary file left behind is harmless; the next export clears
          // old exports before writing.
        }
      }
    }
  }

  static String _fileName(DateTime at) {
    final u = at.toUtc();
    String two(int value) => value.toString().padLeft(2, '0');
    return 'heliolytics-logs-${u.year}${two(u.month)}${two(u.day)}-'
        '${two(u.hour)}${two(u.minute)}${two(u.second)}-'
        '${u.millisecond.toString().padLeft(3, '0')}.txt';
  }

  static Future<void> _removeOldExports(Directory dir) async {
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        if (name.startsWith('heliolytics-logs-') && name.endsWith('.txt')) {
          await entity.delete();
        }
      }
    } catch (_) {
      // Old exports do not block a new one.
    }
  }
}
