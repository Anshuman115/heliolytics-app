import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'fixture_models.dart';

const _areas = ['routes', 'capabilities'];

/// Test-only JSON for routes the server now serves. It pins the live shape
/// and has no copy under `assets/fixtures`.
const _liveArea = 'live';
const _emptySuffix = '.empty.json';

void main() {
  test('assets/fixtures and test/contract_fixtures mirror each other', () {
    for (final area in _areas) {
      final sourceFiles = _jsonFiles(Directory('assets/fixtures/$area'));
      final copyFiles = _jsonFiles(Directory('test/contract_fixtures/$area'));
      final names = {...sourceFiles.keys, ...copyFiles.keys};

      for (final name in names) {
        final source = sourceFiles[name];
        final copy = copyFiles[name];
        expect(
          source,
          isNotNull,
          reason:
              'test/contract_fixtures/$area/$name has no copy under '
              'assets/fixtures/$area',
        );
        expect(
          copy,
          isNotNull,
          reason:
              'assets/fixtures/$area/$name has no copy under '
              'test/contract_fixtures/$area',
        );
        expect(
          copy!.readAsBytesSync(),
          source!.readAsBytesSync(),
          reason:
              '$area/$name differs between assets/fixtures and '
              'test/contract_fixtures',
        );
      }
    }
  });

  test('every contract fixture has a model entry', () {
    for (final file in _contractFixtures()) {
      final key = _modelKey(file);
      expect(
        fixtureModels.containsKey(key),
        isTrue,
        reason: 'fixtureModels has no entry for $key (${file.path})',
      );
    }
  });

  test('every fixture round-trips through its model with the same keys', () {
    for (final file in _contractFixtures()) {
      final key = _modelKey(file);
      final model = fixtureModels[key];
      if (model == null) {
        fail('fixtureModels has no entry for $key (${file.path})');
      }
      if (file.path.endsWith(_emptySuffix)) {
        final populated = File(
          '${file.path.substring(0, file.path.length - _emptySuffix.length)}'
          '.json',
        );
        expect(
          populated.existsSync(),
          isTrue,
          reason:
              '${file.path} has no populated counterpart '
              '${populated.path}',
        );
      }
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final differences = keyDifferences(
        json,
        model.toJson(model.fromJson(json)),
      );
      expect(
        differences,
        isEmpty,
        reason: '${file.path}: ${differences.join('; ')}',
      );
    }
  });

  test('the key check reports added, dropped and matching keys', () {
    const identity = (fromJson: _identityFromJson, toJson: _identityToJson);

    final same = keyDifferences(
      {
        'days': [
          {'date': '2026-12-07', 'steps': null},
        ],
        'user': {'name': 'Ada'},
      },
      identity.toJson(
        identity.fromJson({
          'days': [
            {'date': '2026-12-07', 'steps': null},
          ],
          'user': {'name': 'Ada'},
        }),
      ),
    );
    expect(same, isEmpty);

    final added = keyDifferences(
      {
        'days': [
          {'date': '2026-12-07'},
        ],
      },
      identity.toJson(
        identity.fromJson({
          'days': [
            {'date': '2026-12-07', 'steps': 0},
          ],
        }),
      ),
    );
    expect(added, contains(r'extra key $.days[0].steps'));

    final dropped = keyDifferences(
      {
        'user': {'name': 'Ada', 'id': 7},
      },
      identity.toJson(
        identity.fromJson({
          'user': {'name': 'Ada'},
        }),
      ),
    );
    expect(dropped, contains(r'missing key $.user.id'));
    expect(dropped, isNot(contains(r'missing key $.user.name')));
  });
}

Object _identityFromJson(Map<String, dynamic> json) => json;

Map<String, dynamic> _identityToJson(Object value) =>
    Map<String, dynamic>.from(value as Map);

/// JSON fixture files in [directory], keyed by file name.
Map<String, File> _jsonFiles(Directory directory) {
  if (!directory.existsSync()) return const {};
  return {
    for (final entity in directory.listSync().whereType<File>())
      if (entity.path.endsWith('.json')) entity.uri.pathSegments.last: entity,
  };
}

List<File> _contractFixtures() => [
  for (final area in [..._areas, _liveArea])
    ..._jsonFiles(Directory('test/contract_fixtures/$area')).values,
];

/// `routes/daily-metrics` for both `daily-metrics.json` and
/// `daily-metrics.empty.json`.
String _modelKey(File file) {
  final name = file.uri.pathSegments.last;
  final base = name.endsWith(_emptySuffix)
      ? name.substring(0, name.length - _emptySuffix.length)
      : name.substring(0, name.length - '.json'.length);
  final area = file.parent.uri.pathSegments
      .where((segment) => segment.isNotEmpty)
      .last;
  return '$area/$base';
}

/// Key paths where [actual] differs from [expected]: a key in one map but not
/// the other, recursively through nested objects and the first element of
/// lists. Empty means the key sets match.
List<String> keyDifferences(
  Map<String, dynamic> expected,
  Map<String, dynamic> actual, {
  String path = r'$',
}) {
  final differences = <String>[];
  for (final key in expected.keys) {
    if (!actual.containsKey(key)) {
      differences.add('missing key $path.$key');
    }
  }
  for (final key in actual.keys) {
    if (!expected.containsKey(key)) {
      differences.add('extra key $path.$key');
    }
  }
  for (final key in expected.keys) {
    if (!actual.containsKey(key)) continue;
    final expectedValue = expected[key];
    final actualValue = actual[key];
    if (expectedValue is Map && actualValue is Map) {
      differences.addAll(
        keyDifferences(
          Map<String, dynamic>.from(expectedValue),
          Map<String, dynamic>.from(actualValue),
          path: '$path.$key',
        ),
      );
    } else if (expectedValue is List && actualValue is List) {
      if (expectedValue.isEmpty || actualValue.isEmpty) continue;
      final expectedFirst = expectedValue.first;
      final actualFirst = actualValue.first;
      if (expectedFirst is Map && actualFirst is Map) {
        differences.addAll(
          keyDifferences(
            Map<String, dynamic>.from(expectedFirst),
            Map<String, dynamic>.from(actualFirst),
            path: '$path.$key[0]',
          ),
        );
      }
    }
  }
  return differences;
}
