import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:heliolytics/app/core/app_paths.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

/// Single-byte Huami type codes 0x01..0xFF.
const dumpTypeCodeCount = 255;

/// How far back the dump asks the strap for each type code.
const dumpWindowDays = 2;

typedef DumpProgress = void Function(int index, int total, String code);

class DumpResult {
  final String dumpDir;
  final Map<String, int> codeBytes;

  DumpResult({required this.dumpDir, required this.codeBytes});
}

class StrapDumpService {
  final void Function(String) log;

  StrapDumpService({required this.log});

  Future<DumpResult> runDump({
    required BandLink link,
    required String mac,
    DumpProgress? onProgress,
  }) async {
    final since = DateTime.now().subtract(const Duration(days: dumpWindowDays));

    final appDir = await getApplicationDocumentsDirectory();
    final ts = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-')
        .substring(0, 19);
    final dumpDir = Directory(p.join(appDir.path, appDocsSubdir, 'dump_$ts'));
    await dumpDir.create(recursive: true);
    log('Dump dir: ${dumpDir.path}');

    return dumpTo(
      dumpDir,
      fetch: link.dumpCode,
      battery: () => link.batteryPercent,
      mac: mac,
      since: since,
      onProgress: onProgress,
    );
  }

  /// Walks every type code into [dir]. Bytes are kept for every outcome; a
  /// disconnected or fast-charging strap stops the walk at that code.
  @visibleForTesting
  Future<DumpResult> dumpTo(
    Directory dir, {
    required Future<TypeFetchResult> Function(int code, DateTime since) fetch,
    required int? Function() battery,
    required String mac,
    required DateTime since,
    DumpProgress? onProgress,
  }) async {
    final sw = Stopwatch()..start();
    final codeBytes = <String, int>{};
    final incomplete = <String, String>{};
    String? stoppedAt;
    var totalBytes = 0;

    for (var i = 0; i < dumpTypeCodeCount; i++) {
      final code = i + 1;
      final codeHex = strapRecordKey(code);
      final label = strapRecordLabel(code);

      log('[$codeHex] Fetching ($label) ...');
      onProgress?.call(i, dumpTypeCodeCount, codeHex);

      try {
        final result = await fetch(code, since);
        final raw = result.raw;
        final outcome = result.outcome;

        if (outcome != TypeFetchOutcome.complete) {
          incomplete[codeHex] = outcome.name;
          if (outcome == TypeFetchOutcome.disconnected ||
              outcome == TypeFetchOutcome.fastCharge) {
            stoppedAt = codeHex;
          }
        }

        if (raw.isNotEmpty) {
          final file = File(p.join(dir.path, strapRawFileName(code)));
          await file.writeAsBytes(raw);
          codeBytes[codeHex] = raw.length;
          totalBytes += raw.length;
          if (outcome == TypeFetchOutcome.complete) {
            log('  ✓ $codeHex: ${raw.length} bytes');
          } else {
            log('  ⚠ $codeHex: incomplete (${outcome.name}), '
                '${raw.length} bytes kept');
          }
        } else if (outcome == TypeFetchOutcome.complete) {
          log('  — $codeHex: empty');
        } else {
          log('  ⚠ $codeHex: incomplete (${outcome.name})');
        }
      } catch (e) {
        // One bad code must not abort the other 254.
        log('  ✗ $codeHex: ERROR — $e');
      }

      if (stoppedAt != null) break;
    }

    final manifest = {
      'timestamp': DateTime.now().toIso8601String(),
      'mac': mac,
      'windowDays': dumpWindowDays,
      'since': since.toIso8601String(),
      'battery': battery(),
      'totalBytes': totalBytes,
      'nonEmptyCodes': codeBytes.length,
      'incomplete': incomplete,
      if (stoppedAt != null) 'stoppedAt': stoppedAt,
      'codes': codeBytes,
    };
    final manifestFile = File(p.join(dir.path, 'manifest.json'));
    await manifestFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert(manifest),
    );

    sw.stop();
    log('Dump complete: ${codeBytes.length} types, '
        '${(totalBytes / 1024).toStringAsFixed(1)} KB in '
        '${sw.elapsed.inSeconds}s');

    return DumpResult(dumpDir: dir.path, codeBytes: codeBytes);
  }
}
