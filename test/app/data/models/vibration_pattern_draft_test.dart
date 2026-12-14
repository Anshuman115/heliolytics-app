import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/data/models/vibration_pattern_draft.dart';

void main() {
  test('a stored pattern becomes one pair per two steps', () {
    final draft = VibrationPatternDraft.fromPattern(
      VibrationSlot.incomingCall.defaultPattern,
    );
    expect(draft.pairs, const [
      (on: '300', off: '200'),
      (on: '600', off: '2000'),
    ]);
    expect(draft.pattern, VibrationSlot.incomingCall.defaultPattern);
    expect(draft.totalMs, 3100);
  });

  test('an out of range step keeps its text and marks the draft invalid', () {
    final draft = VibrationPatternDraft.fromPattern(
      VibrationSlot.appAlerts.defaultPattern,
    ).withStep(0, '12000');
    expect(draft.pairs.first.on, '12000');
    expect(draft.isValid, isFalse);
    expect(draft.pattern, isNull);
    expect(draft.outOfRangeIndexes, [0]);
    expect(draft.totalMs, 12600);
  });

  test('a step that is not a number is invalid and counts as 0', () {
    final draft = VibrationPatternDraft.fromPattern(
      VibrationSlot.appAlerts.defaultPattern,
    ).withStep(1, 'abc');
    expect(draft.stepsMs, [300, 0]);
    expect(draft.isValid, isFalse);
  });

  test('a minimum and maximum step are valid', () {
    final draft = VibrationPatternDraft.fromPattern(
      VibrationPattern.tryFrom(const [
        VibrationPattern.minMs,
        VibrationPattern.maxMs,
      ])!,
    );
    expect(draft.isValid, isTrue);
    expect(draft.outOfRangeIndexes, isEmpty);
  });

  test('pairs add and remove, and the last pair stays', () {
    final one = VibrationPatternDraft.fromPattern(
      VibrationSlot.appAlerts.defaultPattern,
    );
    final two = one.withPair(on: '120', off: '600');
    expect(two.pairCount, 2);
    expect(two.stepsMs, [300, 600, 120, 600]);
    expect(two.withoutPair(0).stepsMs, [120, 600]);
    expect(two.withoutPair(0).withoutPair(0).pairCount, 1);
  });

  test('withStep keeps the other typed values', () {
    final draft = VibrationPatternDraft.fromPattern(
      VibrationSlot.appAlerts.defaultPattern,
    ).withPair().withStep(3, '400');
    expect(draft.pairs.last, (on: '100', off: '400'));
    expect(draft.pairs.first, (on: '300', off: '600'));
  });
}
