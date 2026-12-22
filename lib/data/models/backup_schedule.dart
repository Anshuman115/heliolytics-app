/// The daily backup plan OpenPencil draws: one zip at 03:00 while the phone charges,
/// the last seven copies kept, and a 30-day copy history.
abstract final class BackupSchedule {
  /// The hour the daily copy is made, on the phone's clock.
  static const int dailyHour = 3;

  /// How many copies the folder keeps.
  static const int keepCopies = 7;

  /// How many days the dot history covers.
  static const int historyDays = 30;

  /// The next daily run after [now], at [dailyHour] on the same clock as
  /// [now]. A run due exactly now has already happened, so this is tomorrow's.
  static DateTime nextRunAt(DateTime now) {
    final sameDay = now.isUtc
        ? DateTime.utc(now.year, now.month, now.day, dailyHour)
        : DateTime(now.year, now.month, now.day, dailyHour);
    if (sameDay.isAfter(now)) return sameDay;
    return now.isUtc
        ? DateTime.utc(now.year, now.month, now.day + 1, dailyHour)
        : DateTime(now.year, now.month, now.day + 1, dailyHour);
  }
}
