/// The four strap motor patterns the wind down reminder lets the user pick.
///
/// [barMs] alternates on and off from the first bar, as the pattern sheet
/// draws it: Two short is 150 on, 150 off, 150 on. The strap playback pads a
/// trailing on step with a 0 ms off (see the strap reference §6.5).
enum WindDownPattern {
  oneShort('oneShort', 'One short', [200]),
  twoShort('twoShort', 'Two short', [150, 150, 150]),
  threeShort('threeShort', 'Three short', [120, 120, 120, 120, 120]),
  oneLong('oneLong', 'One long', [600]);

  const WindDownPattern(this.wireName, this.label, this.barMs);

  /// The stored name; never the label.
  final String wireName;
  final String label;
  final List<int> barMs;

  /// The pattern stored as [name], or null when it is none of the four.
  static WindDownPattern? tryFromWireName(String? name) {
    for (final pattern in values) {
      if (pattern.wireName == name) return pattern;
    }
    return null;
  }
}
