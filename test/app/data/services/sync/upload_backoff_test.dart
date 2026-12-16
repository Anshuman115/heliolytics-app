import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/sync/upload_backoff.dart';

class _Fixed implements math.Random {
  _Fixed(this.value);

  final double value;

  @override
  bool nextBool() => true;

  @override
  double nextDouble() => value;

  @override
  int nextInt(int max) => 0;
}

void main() {
  group('uploadBackoff', () {
    test('starts at 30 s, spread by plus or minus 20 per cent', () {
      expect(uploadBackoff(1, _Fixed(0)), const Duration(seconds: 24));
      expect(uploadBackoff(1, _Fixed(0.5)), const Duration(seconds: 30));
      expect(uploadBackoff(1, _Fixed(1)), const Duration(seconds: 36));
    });

    test('doubles with each failure in a row', () {
      final waits = [
        for (var n = 1; n <= 6; n++) uploadBackoff(n, _Fixed(0.5)).inSeconds,
      ];

      expect(waits, [30, 60, 120, 240, 480, 960]);
    });

    test('never exceeds 30 minutes, however many failures', () {
      expect(uploadBackoff(7, _Fixed(0.5)), uploadBackoffCap);
      expect(uploadBackoff(500, _Fixed(0.5)), uploadBackoffCap);
      expect(uploadBackoff(500, _Fixed(1)), uploadBackoffCap);
      expect(uploadBackoff(500, _Fixed(0)), const Duration(minutes: 24));
    });
  });

  group('parseRetryAfter', () {
    final now = DateTime.utc(2026, 12, 10, 9);

    test('reads whole seconds', () {
      expect(parseRetryAfter('120', now), const Duration(seconds: 120));
      expect(parseRetryAfter(' 5 ', now), const Duration(seconds: 5));
      expect(parseRetryAfter('0', now), Duration.zero);
    });

    test('reads an HTTP date counted from now; a past date is no wait', () {
      expect(
        parseRetryAfter(HttpDate.format(now.add(const Duration(minutes: 5))), now),
        const Duration(minutes: 5),
      );
      expect(
        parseRetryAfter(HttpDate.format(now.subtract(const Duration(hours: 1))), now),
        Duration.zero,
      );
    });

    test('reads nothing from a missing or unreadable value', () {
      expect(parseRetryAfter(null, now), isNull);
      expect(parseRetryAfter('', now), isNull);
      expect(parseRetryAfter('soon', now), isNull);
      expect(parseRetryAfter('-3', now), isNull);
    });

    test('caps an absurd wait at a day', () {
      expect(parseRetryAfter('99999999999', now), uploadRetryAfterMax);
    });
  });
}
