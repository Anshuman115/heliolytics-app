import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/utils/formatters.dart';

void main() {
  test('a signed value drops its sign once it rounds to zero', () {
    expect(formatSigned(0.34, 1), '+0.3');
    expect(formatSigned(-0.25, 1), '\u22120.3');
    expect(formatSigned(-0.04, 1), '0.0');
    expect(formatSigned(0.04, 1), '0.0');
  });

  test('a goal share reads 100 only once the goal is met', () {
    expect(displayGoalPercent(0, 10000), 0);
    expect(displayGoalPercent(7480, 10000), 75);
    expect(displayGoalPercent(9970, 10000), 99);
    expect(displayGoalPercent(9999, 10000), 99);
    expect(displayGoalPercent(10000, 10000), 100);
    expect(displayGoalPercent(13240, 10000), 132);
  });
}
