/// The two ways the app draws big numbers: plain digits, or dots.
///
/// Small text stays plain either way. The choice is kept on the phone, so a
/// restart draws the same style.
enum NumberStyle {
  plain,
  dots;

  /// The stored name; never the label.
  String get wireName => name;

  /// The style stored as [name], or null when it is neither style.
  static NumberStyle? fromWire(String? value) {
    for (final style in values) {
      if (style.wireName == value) return style;
    }
    return null;
  }
}
