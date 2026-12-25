/// The daily backup plan OpenPencil draws: one zip at 03:00 while the phone charges,
/// the last seven copies kept, and a 30-day copy history.
abstract final class BackupSchedule {
  /// The hour the daily copy is made, on the phone's clock.
  static const int dailyHour = 3;

  /// How many copies the folder keeps.
  static const int keepCopies = 7;

  /// How many days the dot history covers.
  static const int historyDays = 30;
}
