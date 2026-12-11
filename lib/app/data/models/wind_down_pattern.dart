/// The four buzz patterns the wind down reminder lets the user pick.
///
/// [barMs] alternates on and off from the first bar, as the pattern sheet
/// draws it: Double is 300 on, 200 off, 300 on.
enum WindDownPattern {
  softPulse('softPulse', 'Soft pulse', [400]),
  double('double', 'Double', [300, 200, 300]),
  triple('triple', 'Triple', [250, 150, 250, 150, 250]),
  long('long', 'Long', [1200]);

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
