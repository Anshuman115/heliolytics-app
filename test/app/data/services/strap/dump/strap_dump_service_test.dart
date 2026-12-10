import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';

TypeFetchResult _result(
  TypeFetchOutcome outcome, [
  List<int> bytes = const [],
]) => (
  raw: Uint8List.fromList(bytes),
  expected: bytes.length,
  outcome: outcome,
  roundStart: null,
  roundSegments: const [],
);

Future<Directory> _tempDir() async {
  final dir = await Directory.systemTemp.createTemp('strap_dump_test');
  addTearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });
  return dir;
}

Future<Map<String, dynamic>> _manifest(Directory dir) async {
  final file = File('${dir.path}/manifest.json');
  return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
}

void main() {
  test('keeps bytes for every outcome and stops after a disconnect', () async {
    final dir = await _tempDir();
    final logs = <String>[];
    final requested = <int>[];
    final since = DateTime(2026, 12, 8, 12);
    final script = <int, TypeFetchResult>{
      0x01: _result(TypeFetchOutcome.complete, [1, 2, 3, 4]),
      0x02: _result(TypeFetchOutcome.timedOut, [5, 6]),
      0x03: _result(TypeFetchOutcome.complete),
      0x04: _result(TypeFetchOutcome.disconnected),
    };

    final result = await StrapDumpService(log: logs.add).dumpTo(
      dir,
      fetch: (code, since) async {
        requested.add(code);
        return script[code] ?? _result(TypeFetchOutcome.complete);
      },
      battery: () => 84,
      mac: 'AA:BB:CC:DD:EE:FF',
      since: since,
    );

    expect(requested, [1, 2, 3, 4]);
    expect(await File('${dir.path}/0x01_raw.bin').readAsBytes(), [1, 2, 3, 4]);
    expect(await File('${dir.path}/0x02_raw.bin').readAsBytes(), [5, 6]);
    expect(await File('${dir.path}/0x03_raw.bin').exists(), isFalse);

    expect(logs, contains('  ✓ 0x01: 4 bytes'));
    expect(logs, contains('  ⚠ 0x02: incomplete (timedOut), 2 bytes kept'));
    expect(logs, contains('  — 0x03: empty'));
    expect(logs, contains('  ⚠ 0x04: incomplete (disconnected)'));

    final manifest = await _manifest(dir);
    expect(manifest['codes'], {'0x01': 4, '0x02': 2});
    expect(manifest['incomplete'], {
      '0x02': 'timedOut',
      '0x04': 'disconnected',
    });
    expect(manifest['stoppedAt'], '0x04');
    expect(manifest['nonEmptyCodes'], 2);
    expect(manifest['totalBytes'], 6);
    expect(manifest['battery'], 84);
    expect(manifest['mac'], 'AA:BB:CC:DD:EE:FF');
    expect(manifest['since'], since.toIso8601String());

    expect(result.dumpDir, dir.path);
    expect(result.codeBytes, {'0x01': 4, '0x02': 2});
  });

  test('fast-charge stops the dump like a disconnect', () async {
    final dir = await _tempDir();
    final logs = <String>[];
    final requested = <int>[];
    final script = <int, TypeFetchResult>{
      0x01: _result(TypeFetchOutcome.complete, [7]),
      0x02: _result(TypeFetchOutcome.fastCharge, [8, 9]),
    };

    final result = await StrapDumpService(log: logs.add).dumpTo(
      dir,
      fetch: (code, since) async {
        requested.add(code);
        return script[code] ?? _result(TypeFetchOutcome.complete);
      },
      battery: () => null,
      mac: 'AA:BB:CC:DD:EE:FF',
      since: DateTime(2026, 12, 8, 12),
    );

    expect(requested, [1, 2]);
    expect(await File('${dir.path}/0x02_raw.bin').readAsBytes(), [8, 9]);
    expect(logs, contains('  ⚠ 0x02: incomplete (fastCharge), 2 bytes kept'));

    final manifest = await _manifest(dir);
    expect(manifest['incomplete'], {'0x02': 'fastCharge'});
    expect(manifest['stoppedAt'], '0x02');
    expect(manifest['codes'], {'0x01': 1, '0x02': 2});
    expect(manifest['totalBytes'], 3);
    expect(manifest['battery'], isNull);
    expect(result.codeBytes, {'0x01': 1, '0x02': 2});
  });
}
