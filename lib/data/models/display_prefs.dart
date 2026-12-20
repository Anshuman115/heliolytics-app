/// The unit system the Preferences screen offers: `metric` or `imperial`.
enum UnitSystem {
  metric,
  imperial;

  /// The value the profile stores.
  String get wireName => name;

  /// The system stored as [value], or null when it is neither.
  static UnitSystem? fromWire(String? value) {
    for (final system in values) {
      if (system.wireName == value) return system;
    }
    return null;
  }
}

/// The weekday a week starts on: `monday`, `sunday` or `saturday`.
enum WeekStart {
  monday(DateTime.monday),
  sunday(DateTime.sunday),
  saturday(DateTime.saturday);

  const WeekStart(this.weekday);

  /// The `DateTime.monday` to `DateTime.sunday` number of the first day.
  final int weekday;

  /// The value the profile stores.
  String get wireName => name;

  /// The start stored as [value], or null when it is none of the three.
  static WeekStart? fromWire(String? value) {
    for (final start in values) {
      if (start.wireName == value) return start;
    }
    return null;
  }
}
