import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/import_result.dart';

void main() {
  group('ImportResult', () {
    test('parses what the restore put back', () {
      final json =
          jsonDecode(
                File(
                  'assets/fixtures/routes/import-result.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;

      final result = ImportResult.fromJson(json);

      expect(result.records, 120000);
      expect(result.settings, 12);
      expect(result.skipped, 0);
      expect(result.nothingNew, isFalse);
    });

    test('a copy that added nothing reports nothing new', () {
      final result = ImportResult.fromJson({
        'records': 0,
        'settings': 0,
        'skipped': 4200,
      });

      expect(result.nothingNew, isTrue);
    });

    test('round trips the fixture without losing a key', () {
      final result = ImportResult.fromJson(
        jsonDecode(
              File(
                'assets/fixtures/routes/import-result.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>,
      );

      expect(ImportResult.fromJson(result.toJson()).toJson(), result.toJson());
    });
  });
}
