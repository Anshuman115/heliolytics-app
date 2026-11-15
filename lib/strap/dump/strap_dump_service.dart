import 'dart:convert';
import 'dart:io';

import 'package:heliolytics/core/app_paths.dart';
import 'package:heliolytics/strap/link/band_link.dart';
import 'package:heliolytics/strap/fetch/record_types.dart';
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
    final sw = Stopwatch()..start();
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

    final codeBytes = <String, int>{};
    var totalBytes = 0;

    for (var i = 0; i < dumpTypeCodeCount; i++) {
      final code = i + 1;
      final codeHex = strapRecordKey(code);
      final label = strapRecordLabel(code);

      log('[$codeHex] Fetching ($label) ...');
      onProgress?.call(i, dumpTypeCodeCount, codeHex);

      try {
        final result = await link.dumpCode(code, since);
        final raw = result.raw;

        if (raw.isNotEmpty) {
          final file = File(p.join(dumpDir.path, strapRawFileName(code)));
          await file.writeAsBytes(raw);
          codeBytes[codeHex] = raw.length;
          totalBytes += raw.length;
          log('  ✓ $codeHex: ${raw.length} bytes');
        } else {
          log('  — $codeHex: empty');
        }
      } catch (e) {
        // One bad code must not abort the other 254.
        log('  ✗ $codeHex: ERROR — $e');
      }
    }

    final manifest = {
      'timestamp': DateTime.now().toIso8601String(),
      'mac': mac,
      'windowDays': dumpWindowDays,
      'since': since.toIso8601String(),
      'battery': link.batteryPercent,
      'totalBytes': totalBytes,
      'nonEmptyCodes': codeBytes.length,
      'codes': codeBytes,
    };
    final manifestFile = File(p.join(dumpDir.path, 'manifest.json'));
    await manifestFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert(manifest),
    );

    sw.stop();
    log('Dump complete: ${codeBytes.length} types, '
        '${(totalBytes / 1024).toStringAsFixed(1)} KB in '
        '${sw.elapsed.inSeconds}s');

    return DumpResult(dumpDir: dumpDir.path, codeBytes: codeBytes);
  }
}
