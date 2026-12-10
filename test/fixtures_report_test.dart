// The report is the point of this test, so print is intentional.
// ignore_for_file: avoid_print

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Lists every bundled fixture. Fails only in merge mode, when the fixtures
/// must already be gone:
///
/// ```
/// FIXTURES_ASSERT_EMPTY=1 fvm flutter test test/fixtures_report_test.dart
/// ```
void main() {
  test('lists bundled fixtures', () {
    final entries = <String>[
      ..._report('assets/fixtures/routes', 'route'),
      ..._report('assets/fixtures/capabilities', 'capability'),
      ..._report('assets/fixtures/demo', 'demo'),
    ];
    for (final entry in entries) {
      print(entry);
    }
    print('total: ${entries.length}');

    if (Platform.environment['FIXTURES_ASSERT_EMPTY'] == '1') {
      expect(entries, isEmpty, reason: 'Fixtures must be deleted before merge');
    }
  });
}

Iterable<String> _report(String directory, String prefix) sync* {
  final dir = Directory(directory);
  if (!dir.existsSync()) return;
  final files =
      dir
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    yield '$prefix: ${file.path}';
  }
}
