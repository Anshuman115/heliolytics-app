import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/check_in.dart';

void main() {
  test('CheckIn round trips every field', () {
    final checkIn = CheckIn(
      dayKey: '2026-12-06',
      score: 4,
      answeredAt: DateTime.utc(2026, 12, 6, 6, 58),
    );

    expect(CheckIn.fromJson(checkIn.toJson()).toJson(), checkIn.toJson());
  });

  test('CheckIn carries a day with no answer', () {
    const checkIn = CheckIn(dayKey: '2026-12-06');

    final json = checkIn.toJson();

    expect(json, {'dayKey': '2026-12-06'});
    expect(checkIn.isScored, isFalse);
    expect(CheckIn.fromJson(json).toJson(), json);
  });

  test('CheckIn keeps the score bounds the Feel scale draws', () {
    CheckIn atScore(int score) => CheckIn(dayKey: '2026-12-06', score: score);

    expect(atScore(1).isScored, isTrue);
    expect(atScore(5).isScored, isTrue);
    expect(atScore(6).isScored, isFalse);
  });
}
