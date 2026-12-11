import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/api/api_path.dart';

void main() {
  group('ApiPath.isValidId', () {
    test('accepts an ordinary opaque id', () {
      expect(ApiPath.isValidId('slp_01J'), isTrue);
      expect(ApiPath.isValidId('exp-09'), isTrue);
      expect(ApiPath.isValidId('a' * ApiPath.maxIdLength), isTrue);
    });

    test('rejects an empty id, dot and dot dot', () {
      expect(ApiPath.isValidId(''), isFalse);
      expect(ApiPath.isValidId('.'), isFalse);
      expect(ApiPath.isValidId('..'), isFalse);
    });

    test('rejects an id longer than 128 characters', () {
      expect(ApiPath.isValidId('a' * (ApiPath.maxIdLength + 1)), isFalse);
    });

    test('rejects control characters', () {
      expect(ApiPath.isValidId('a\u0000b'), isFalse);
      expect(ApiPath.isValidId('a\u001fb'), isFalse);
      expect(ApiPath.isValidId('a\u007fb'), isFalse);
    });
  });

  group('ApiPath.segment', () {
    test('keeps reserved punctuation inside one path segment', () {
      final encoded = ApiPath.segment('a/b?c#d%');

      expect(encoded, 'a%2Fb%3Fc%23d%25');
      expect(Uri.parse('/api/sleep/$encoded').pathSegments, [
        'api',
        'sleep',
        'a/b?c#d%',
      ]);
    });

    test('throws before a request can be built for an invalid id', () {
      for (final id in ['', '.', '..', 'a' * 129, 'a\u0001b']) {
        expect(
          () => ApiPath.segment(id),
          throwsA(isA<ArgumentError>()),
          reason: id,
        );
      }
    });
  });

  group('ApiPath.day', () {
    test('returns a real calendar day unchanged', () {
      expect(ApiPath.day('2026-02-28'), '2026-02-28');
      expect(ApiPath.day('2024-02-29'), '2024-02-29');
    });

    test('rejects an impossible calendar date', () {
      expect(() => ApiPath.day('2026-02-30'), throwsFormatException);
      expect(() => ApiPath.day('2026-13-01'), throwsFormatException);
      expect(() => ApiPath.day('abc'), throwsFormatException);
    });
  });
}
