import 'package:heliolytics/app/data/models/vibration_pattern.dart';

/// The pattern being edited on a pattern page, one ON/OFF pair at a time.
///
/// Each pair is what the user typed, so a value outside
/// [VibrationPattern.minMs]..[VibrationPattern.maxMs] or text that is not a
/// number stays on the page and marks the draft invalid instead of being
/// dropped. [pattern] is the valid pattern, or null while any step is invalid.
class VibrationPatternDraft {
  /// One pair as typed: the ON and OFF text.
  const VibrationPatternDraft(this.pairs);

  /// A pair list where both steps of every pair are valid.
  static VibrationPatternDraft fromPattern(VibrationPattern pattern) =>
      VibrationPatternDraft([
        for (var i = 0; i + 1 < pattern.onOffMs.length; i += 2)
          (on: '${pattern.onOffMs[i]}', off: '${pattern.onOffMs[i + 1]}'),
      ]);

  /// The pairs as typed, ON then OFF.
  final List<({String on, String off})> pairs;

  int get pairCount => pairs.length;

  /// Every step in order, as typed, ON and OFF alternating.
  List<String> get steps => [
    for (final pair in pairs) ...[pair.on, pair.off],
  ];

  /// Every step as a number, in order; a step that is not a number is 0.
  List<int> get stepsMs => [for (final step in steps) int.tryParse(step) ?? 0];

  /// The pattern the steps make, or null while a step is not a number or is
  /// outside the model's range.
  VibrationPattern? get pattern => VibrationPattern.tryFrom(stepsMs);

  bool get isValid => pattern != null;

  /// The steps whose value is outside the range, in order.
  List<int> get outOfRangeIndexes => [
    for (var i = 0; i < steps.length; i++)
      if (_isOutOfRange(stepsMs[i])) i,
  ];

  /// The total of the steps as typed, for the timeline.
  int get totalMs => stepsMs.fold(0, (sum, ms) => sum + ms);

  /// The draft with one step replaced, keeping every other typed value.
  VibrationPatternDraft withStep(int index, String value) =>
      VibrationPatternDraft([
        for (var i = 0; i < pairs.length; i++)
          (
            on: i * 2 == index ? value : pairs[i].on,
            off: i * 2 + 1 == index ? value : pairs[i].off,
          ),
      ]);

  /// The draft with one pair added at the end.
  VibrationPatternDraft withPair({String on = '100', String off = '200'}) =>
      VibrationPatternDraft([...pairs, (on: on, off: off)]);

  /// The draft without pair [index]; a draft keeps at least one pair.
  VibrationPatternDraft withoutPair(int index) {
    if (pairs.length <= 1) return this;
    return VibrationPatternDraft([
      for (var i = 0; i < pairs.length; i++)
        if (i != index) pairs[i],
    ]);
  }

  /// The ON durations, one per pair.
  List<int> get onMs => [for (final pair in pairs) int.tryParse(pair.on) ?? 0];

  /// The OFF durations, one per pair.
  List<int> get offMs => [
    for (final pair in pairs) int.tryParse(pair.off) ?? 0,
  ];

  static bool _isOutOfRange(int ms) =>
      ms < VibrationPattern.minMs || ms > VibrationPattern.maxMs;
}
