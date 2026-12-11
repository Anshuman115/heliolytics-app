/// The buzz patterns the wake alarm lets the user pick.
///
/// [barMs] alternates on and off from the first bar, as the pattern row draws
/// it: Rise is 300 on, 200 off, 300 on, 200 off, 600 on.
enum WakeBuzzPattern {
  rise('rise', 'Rise', [300, 200, 300, 200, 600]);

  const WakeBuzzPattern(this.wireName, this.label, this.barMs);

  /// The stored name; never the label.
  final String wireName;
  final String label;
  final List<int> barMs;

  /// The pattern stored as [name], or null when it is none of them.
  static WakeBuzzPattern? tryFromWireName(String? name) {
    for (final pattern in values) {
      if (pattern.wireName == name) return pattern;
    }
    return null;
  }
}
