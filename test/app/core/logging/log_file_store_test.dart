import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/logging/log_file_store.dart';
import 'package:heliolytics/app/core/logging/log_record.dart';

void main() {
  group('sequenced store', () {
    test('assigns durable sequences and emits only valid writes', () async {
      final dir = await _tempDir();
      final store = LogFileStore(directory: dir);
      final seen = <LogRecord>[];
      final subscription = store.records.listen(seen.add);

      await store.append(storedLine(DateTime.utc(2026, 12, 13), 'first'));
      await store.append('not json');
      await store.flush();
      await pump();

      expect(seen, hasLength(1));
      expect(seen.single.sequence, 1);
      expect(seen.single.message, 'first');
      final page = await store.page(offset: 0, limit: null);
      expect(page.failed, isFalse);
      expect(page.entries, hasLength(1));
      expect(page.entries.single.sequence, 1);
      expect(page.newestSequence, 1);
      expect(await store.readAllLines(), hasLength(2));
      await subscription.cancel();
    });

    test('sequence continues across restart and clear', () async {
      final dir = await _tempDir();
      final first = LogFileStore(directory: dir);
      await first.append(storedLine(DateTime.utc(2026, 12, 13, 8), 'one'));
      expect((await first.page(limit: null)).newestSequence, 1);

      final second = LogFileStore(directory: dir);
      await second.append(storedLine(DateTime.utc(2026, 12, 13, 9), 'two'));
      expect((await second.page(limit: null)).newestSequence, 2);

      expect(await second.clear(), isTrue);
      final third = LogFileStore(directory: dir);
      await third.append(storedLine(DateTime.utc(2026, 12, 13, 10), 'three'));
      final page = await third.page(limit: null);
      expect(page.newestSequence, 3);
      expect(page.entries.single.message, 'three');
    });

    test('identical valid events keep separate sequences', () async {
      final dir = await _tempDir();
      final store = LogFileStore(directory: dir);
      final at = DateTime.utc(2026, 12, 13, 9);
      await store.append(storedLine(at, 'same', level: 'error'));
      await store.append(storedLine(at, 'same', level: 'error'));

      final page = await store.page(offset: 0, limit: null);

      expect(page.entries, hasLength(2));
      expect(page.entries.map((entry) => entry.sequence), [2, 1]);
      expect(page.entries.every((entry) => entry.message == 'same'), isTrue);
    });

    test(
      '1,005 entries across midnight page newest first after rotation',
      () async {
        final dir = await _tempDir();
        final store = LogFileStore(directory: dir);
        final base = DateTime.utc(2026, 12, 12, 22);
        const count = 1005;
        for (var i = 0; i < count; i++) {
          final level = i % 7 == 0
              ? 'error'
              : i % 5 == 0
              ? 'warning'
              : 'info';
          unawaited(
            store.append(
              storedLine(
                base.add(Duration(minutes: i)),
                'entry $i ${'x' * 1050}',
                level: level,
              ),
            ),
          );
        }
        await store.flush();

        expect(File('${dir.path}/app-1.jsonl').existsSync(), isTrue);

        final first = await store.page(offset: 0, limit: 50);
        expect(first.failed, isFalse);
        expect(first.entries, hasLength(50));
        expect(first.entries.first.message, contains('entry 1004'));
        expect(first.entries.last.message, contains('entry 955'));
        expect(first.hasMore, isTrue);
        expect(first.newestSequence, 1005);

        final second = await store.page(offset: 50, limit: 50);
        expect(second.entries.first.message, contains('entry 954'));
        expect(second.entries.last.message, contains('entry 905'));
        expect(second.hasMore, isTrue);

        final tail = await store.page(offset: 1000, limit: 50);
        expect(tail.entries, hasLength(5));
        expect(tail.entries.first.message, contains('entry 4'));
        expect(tail.entries.last.message, contains('entry 0'));
        expect(tail.hasMore, isFalse);

        final all = await store.page(offset: 0, limit: null);
        expect(all.entries, hasLength(count));
        expect(all.entries.first.level?.name, 'info');
        expect(all.entries.last.level?.name, 'error');

        final restarted = LogFileStore(directory: dir);
        final afterRestart = await restarted.page(offset: 0, limit: null);
        expect(afterRestart.entries, hasLength(count));
        expect(afterRestart.entries.first.message, contains('entry 1004'));
        expect(afterRestart.newestSequence, 1005);
      },
    );
  });

  group('damaged files', () {
    test('malformed lines and invalid bytes are skipped, not fatal', () async {
      final dir = await _tempDir();
      final old = DateTime.utc(2026, 12, 11, 23, 59);
      final fresh = DateTime.utc(2026, 12, 12, 0, 1);
      File(
        '${dir.path}/app-4.jsonl',
      ).writeAsStringSync('${storedLine(old, 'old day')}\n');
      File(
        '${dir.path}/app-1.jsonl',
      ).writeAsBytesSync([0xff, 0xfe, 0x00, 0x41, 0x0a]);
      File('${dir.path}/app-0.jsonl').writeAsStringSync(
        '${storedLine(fresh, 'new day')}\n'
        'not json\n'
        '{"ts":"not-a-date","message":"bad"}\n'
        '{"message":"no ts"}\n'
        'partial',
      );

      final store = LogFileStore(directory: dir);
      final page = await store.page(offset: 0, limit: null);

      expect(page.failed, isFalse);
      expect(page.entries.map((entry) => entry.text), ['new day', 'old day']);
      expect(await store.readAllLines(), isNotEmpty);
    });

    test('an unreadable retained path is a failed read, not empty', () async {
      final dir = await _tempDir();
      Directory('${dir.path}/app-0.jsonl').createSync();
      final store = LogFileStore(directory: dir);

      final page = await store.page(offset: 0, limit: null);

      expect(page.failed, isTrue);
      expect(page.error, isA<FileSystemException>());
      expect(page.entries, isEmpty);
      expect(await store.readAllLines(), isEmpty);
    });

    test(
      'rotation moves a damaged active file aside and keeps logging',
      () async {
        final dir = await _tempDir();
        File('${dir.path}/app-0.jsonl')
          ..createSync(recursive: true)
          ..writeAsStringSync('x' * logFileMaxBytes);
        final store = LogFileStore(directory: dir);
        final at = DateTime.utc(2026, 12, 12, 9);

        await store.append(storedLine(at, 'after rotation'));
        final page = await store.page(offset: 0, limit: null);

        expect(File('${dir.path}/app-1.jsonl').existsSync(), isTrue);
        expect(page.failed, isFalse);
        expect(page.entries.single.text, 'after rotation');
      },
    );

    test('stored levels keep their names for the level filters', () async {
      final dir = await _tempDir();
      final store = LogFileStore(directory: dir);
      final at = DateTime.utc(2026, 12, 13, 9);
      final levels = [
        'verbose',
        'debug',
        'info',
        'warning',
        'error',
        'critical',
        'unknown',
      ];
      for (var i = 0; i < levels.length; i++) {
        await store.append(
          storedLine(at.add(Duration(seconds: i)), levels[i], level: levels[i]),
        );
      }

      final page = await store.page(offset: 0, limit: null);

      expect(page.entries.map((entry) => entry.level?.name), [
        null,
        'critical',
        'error',
        'warning',
        'info',
        'debug',
        'verbose',
      ]);
      expect(page.entries.first.levelLabel, 'INFO');
    });
  });

  group('clear', () {
    test(
      'waits for earlier writes, removes files, and keeps later writes',
      () async {
        final dir = await _tempDir();
        final store = LogFileStore(directory: dir);
        final at = DateTime.utc(2026, 12, 12, 10);
        final pending = store.append(storedLine(at, 'queued before clear'));
        final clearing = store.clear();

        await Future.wait([pending, clearing]);
        final cleared = await store.page(offset: 0, limit: null);
        expect(cleared.failed, isFalse);
        expect(cleared.entries, isEmpty);
        expect(File('${dir.path}/app-0.jsonl').existsSync(), isFalse);

        await store.append(
          storedLine(at.add(const Duration(seconds: 1)), 'after'),
        );
        await store.flush();
        final restarted = LogFileStore(directory: dir);
        final page = await restarted.page(offset: 0, limit: null);

        expect(page.failed, isFalse);
        expect(page.entries.single.text, 'after');
      },
    );

    test(
      'reports false when the directory cannot be read or emptied',
      () async {
        final dir = await Directory.systemTemp.createTemp('helio_log_clear');
        addTearDown(() => dir.delete(recursive: true));
        final missing = Directory('${dir.path}/missing');
        final store = LogFileStore(directory: missing);

        expect(await store.clear(), isFalse);
      },
    );
  });
}

Future<Directory> _tempDir() async {
  final dir = await Directory.systemTemp.createTemp('helio_log_store');
  addTearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });
  File('${dir.path}/$logFormatMarkerName').writeAsStringSync('2');
  return dir;
}

Future<void> pump() => Future<void>.delayed(Duration.zero);

String storedLine(DateTime at, String message, {String level = 'info'}) =>
    jsonEncode({
      'ts': at.toIso8601String(),
      'level': level,
      'message': message,
    });
