import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';

import 'package:heliolytics/app/core/logging/log_exporter.dart';
import 'package:heliolytics/app/core/logging/log_file_store.dart';

void main() {
  test(
    'the actual exported file is allowlisted, dated and level-tagged',
    () async {
      final storeDir = await _logDir('helio_log_export_store');
      final exportDir = await _tempDir('helio_log_export_files');
      final store = LogFileStore(directory: storeDir);
      final base = DateTime.utc(2026, 12, 12, 22);
      for (var i = 0; i < 1000; i++) {
        unawaited(
          store.append(
            storedLine(
              base.add(Duration(minutes: i)),
              'routine event $i',
              level: i % 2 == 0 ? 'info' : 'warning',
            ),
          ),
        );
      }
      await store.flush();

      final samples = <(String, String)>[
        ('hrv=52 rhr=41 breath=14.2', 'info'),
        ('X-Custom: value', 'warning'),
        ('GET /path?private=abc', 'info'),
        ('restored saved upload xyz', 'info'),
        ('Authorization: Bearer SECRET', 'error'),
        ('{"steps":1234,"heartRate":72}', 'info'),
        ('AA:BB:CC:DD:EE:FF 0123456789abcdef0123456789abcdef', 'info'),
        ('[sync] run=2 phase=idle event=run_end foo=bar', 'info'),
        ('[sync] run=3 phase=idle event=run_end reason=hunter2', 'info'),
        ('password=hunter2 token=abc', 'error'),
        ('[unknown] secret body', 'info'),
        ('Band connected and saved', 'info'),
      ];
      const finalSync = [
        '[sync] run=1 phase=connecting event=run_start trigger=manual '
            'link=connected lease=none',
        '[sync] run=1 phase=connecting event=phase_start lease=none',
        '[sync] run=1 phase=fetching event=phase_start lease=none',
        '[sync] run=1 phase=fetching event=lease lease=sync',
        '[sync] run=1 phase=fetching event=kind_done kind=0x01 '
            'from=2026-01-01T00:00:00.000Z to=2026-12-19T08:14:02.330367Z '
            'bytes=4096 elapsed_ms=1200 outcome=complete',
        '[sync] run=1 phase=fetching event=lease lease=none',
        '[sync] run=1 phase=uploading event=phase_start lease=none',
        '[sync] run=1 phase=uploading event=part_receipt part=1 '
            'bytes=3380000 elapsed_ms=1270 receipt=accepted stored_rows=42',
        '[sync] run=1 phase=uploading event=phase_end elapsed_ms=1300 '
            'lease=none',
        '[sync] run=1 phase=idle event=run_end outcome=accepted partial=false '
            'stored_rows=42 elapsed_ms=163000 lease=none',
        '[sync] run=2 phase=fetching event=kind_done kind=0x05 '
            'from=2026-01-01T00:00:00.000Z to=2026-12-19T08:14:02.330367Z '
            'bytes=4096 elapsed_ms=1200 outcome=complete shared_elapsed=true',
        '[sync] run=3 phase=idle event=run_end reason=settings',
        '[sync] run=3 phase=idle event=run_end reason=local_save',
      ];
      final allSamples = [
        for (final sample in samples) sample,
        for (final line in finalSync) (line, 'info'),
      ];
      for (var i = 0; i < allSamples.length; i++) {
        await store.append(
          storedLine(
            base.add(Duration(minutes: 1000 + i)),
            allSamples[i].$1,
            level: allSamples[i].$2,
          ),
        );
      }

      late String sharedPath;
      late String sharedText;
      final exporter = LogExporter(
        store: store,
        temporaryDirectory: () async => exportDir,
        now: () => DateTime.utc(2026, 12, 19, 10),
        share: (params) async {
          sharedPath = params.files!.single.path;
          sharedText = await File(sharedPath).readAsString();
          return const ShareResult('', ShareResultStatus.success);
        },
      );

      final result = await exporter.export();
      final count = 1000 + allSamples.length;

      expect(result.shared, isTrue);
      expect(result.entries, count);
      expect(File(sharedPath).existsSync(), isTrue);
      expect(sharedText, startsWith('Heliolytics logs\n'));
      expect(sharedText, contains('Entries: $count (newest first)'));

      for (final secret in [
        'hrv=52',
        'rhr=41',
        'breath=14.2',
        'X-Custom',
        'private=abc',
        '/path',
        'xyz',
        'SECRET',
        'Bearer',
        '"steps"',
        'heartRate',
        '1234',
        'AA:BB:CC:DD:EE:FF',
        '0123456789abcdef0123456789abcdef',
        'foo=bar',
        'hunter2',
        'password',
        'token=abc',
        'unknown',
        'secret body',
      ]) {
        expect(sharedText, isNot(contains(secret)), reason: secret);
      }

      expect(sharedText, contains('event recorded'));
      expect(sharedText, contains('HTTP GET'));
      expect(sharedText, contains('restored saved'));
      expect(sharedText, contains('connected saved'));
      expect(
        sharedText,
        contains(
          '[sync] run=1 phase=connecting event=run_start trigger=manual '
          'link=connected lease=none',
        ),
      );
      for (final line in finalSync) {
        for (final token in line.substring('[sync] '.length).split(' ')) {
          expect(sharedText, contains(token), reason: line);
        }
      }
      expect(
        RegExp(r'\[sync\] trace withheld').allMatches(sharedText).length,
        2,
      );

      final body = sharedText.split('----\n').last.trimRight();
      final lines = body.split('\n');
      expect(lines, hasLength(count));
      final linePattern = RegExp(
        r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?Z '
        r'(INFO|WARN|ERROR|CRIT|DEBUG|VERB) ',
      );
      for (final line in lines) {
        expect(linePattern.hasMatch(line), isTrue, reason: line);
      }
    },
  );

  test('cancel keeps history, removes its file, and a retry shares', () async {
    final storeDir = await _logDir('helio_log_cancel_store');
    final exportDir = await _tempDir('helio_log_cancel_files');
    final stale = File('${exportDir.path}/heliolytics-logs-stale.txt')
      ..writeAsStringSync('old');
    final store = await _storeWithTwoLines(storeDir);
    final attempted = <String>[];
    String? retryText;
    var calls = 0;
    final exporter = LogExporter(
      store: store,
      temporaryDirectory: () async => exportDir,
      share: (params) async {
        calls++;
        final file = File(params.files!.single.path);
        attempted.add(file.path);
        final text = await file.readAsString();
        if (calls == 1) {
          return const ShareResult('', ShareResultStatus.dismissed);
        }
        retryText = text;
        return const ShareResult('', ShareResultStatus.success);
      },
    );

    final first = await exporter.export();

    expect(first.cancelled, isTrue);
    expect(first.failed, isFalse);
    expect(File(attempted.single).existsSync(), isFalse);
    expect(stale.existsSync(), isFalse);
    expect(exportDir.listSync(), isEmpty);
    expect((await store.page(limit: null)).entries, hasLength(2));

    final second = await exporter.export();

    expect(second.shared, isTrue);
    expect(second.entries, 2);
    expect(retryText, contains('Entries: 2'));
    expect((await store.page(limit: null)).entries, hasLength(2));
  });

  test('a failed share cleans up, keeps history, and a retry works', () async {
    final storeDir = await _logDir('helio_log_fail_store');
    final exportDir = await _tempDir('helio_log_fail_files');
    final store = await _storeWithTwoLines(storeDir);
    var fail = true;
    var attempts = 0;
    final exporter = LogExporter(
      store: store,
      temporaryDirectory: () async => exportDir,
      share: (_) async {
        attempts++;
        if (fail) throw StateError('no share sheet');
        return const ShareResult('', ShareResultStatus.success);
      },
    );

    final first = await exporter.export();

    expect(first.failed, isTrue);
    expect(first.error, isA<StateError>());
    expect(exportDir.listSync(), isEmpty);
    expect((await store.page(limit: null)).entries, hasLength(2));

    fail = false;
    final second = await exporter.export();

    expect(second.shared, isTrue);
    expect(attempts, 2);
    expect((await store.page(limit: null)).entries, hasLength(2));
  });

  test(
    'a failed store read fails the export without opening the sheet',
    () async {
      final storeDir = await _logDir('helio_log_read_store');
      final exportDir = await _tempDir('helio_log_read_files');
      Directory('${storeDir.path}/app-0.jsonl').createSync();
      final store = LogFileStore(directory: storeDir);
      var shareCalls = 0;
      final exporter = LogExporter(
        store: store,
        temporaryDirectory: () async => exportDir,
        share: (_) async {
          shareCalls++;
          return const ShareResult('', ShareResultStatus.success);
        },
      );

      final page = await store.page(offset: 0, limit: null);
      final result = await exporter.export();

      expect(page.failed, isTrue);
      expect(result.failed, isTrue);
      expect(result.entries, 0);
      expect(result.error, isA<FileSystemException>());
      expect(shareCalls, 0);
      expect(exportDir.listSync(), isEmpty);
    },
  );
}

Future<Directory> _logDir(String prefix) async {
  final dir = await _tempDir(prefix);
  File('${dir.path}/$logFormatMarkerName').writeAsStringSync('2');
  return dir;
}

Future<Directory> _tempDir(String prefix) async {
  final dir = await Directory.systemTemp.createTemp(prefix);
  addTearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });
  return dir;
}

Future<LogFileStore> _storeWithTwoLines(Directory dir) async {
  final at = DateTime.utc(2026, 12, 19, 9);
  final store = LogFileStore(directory: dir);
  await store.append(storedLine(at, 'first'));
  await store.append(storedLine(at, 'second'));
  return store;
}

String storedLine(DateTime at, String message, {String level = 'info'}) =>
    jsonEncode({
      'ts': at.toIso8601String(),
      'level': level,
      'message': message,
    });
