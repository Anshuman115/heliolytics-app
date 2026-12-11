import 'package:intl/intl.dart';

/// Every word and number format on Health metrics › Habit Age. Pen's frames
/// for `health-metrics/habit-age` carry the text; the controller carries the
/// age, the pace, the habits and the coverage.
abstract final class HabitAgeCopy {
  static const String title = 'Habit Age';
  static const String caption = 'HABIT AGE';

  // Hero.
  static const String unit = 'years';
  static const String estimateNote = 'an estimate, not a verdict';
  static const String savedCopyNote = 'saved copy';
  static const String buildingChip = 'Your age for now';
  static const String notEnoughDataChip = 'Not enough data';
  static const String needsProfileChip = 'Needs a profile';
  static const String failedCaption = '\u2014';

  /// `Updated Sun`: the estimate that arrived on the Sunday before the week.
  static String updated(String weekStart) => 'Updated ${_weekday(weekStart)}';

  /// `First estimate Sun`: the next estimate while the week is still building.
  static String firstEstimate(String? nextUpdate) => nextUpdate == null
      ? 'First estimate'
      : 'First estimate ${_weekday(nextUpdate)}';

  /// `Last 23 Nov`: the week whose estimate is still missing.
  static String last(String? weekStart) =>
      weekStart == null ? 'Last' : 'Last ${_dayMonth(weekStart)}';

  /// `Likely 30–33`: the likely range, whole years.
  static String likelyRange(double? low, double? high) {
    if (low == null || high == null) return 'Likely';
    return 'Likely ${low.round()}\u2013${high.round()}';
  }

  /// `You, 34`: the user's age against the estimate.
  static String youAge(int? age) => age == null ? 'You' : 'You, $age';

  static const String _nextUpdatePrefix = 'Next update ';

  static String nextUpdate(String? nextUpdate) => nextUpdate == null
      ? 'Next update'
      : '$_nextUpdatePrefix${_weekdayFull(nextUpdate)}';

  // Pace card.
  static const String paceCaption = 'PACE OF AGING';
  static const String paceSlower = 'Slower';
  static const String paceSame = 'Same';
  static const String paceFaster = 'Faster';

  /// `Slower · 0.8x`: the pace word and its figure.
  static String pace(String word, double? pace) {
    if (pace == null) return word;
    return '$word$_dot${_signedTenths(pace)}x';
  }

  static const String paceNoteSlower = 'A little slower lately.';
  static const String paceNoteSame = 'Holding steady lately.';
  static const String paceNoteFaster = 'A little faster lately.';

  /// The scale is fixed from −1x to 3x; only the marker moves.
  static const List<String> paceTicks = ['\u22121x', '1x', '3x'];

  // Habits card.
  static const String habitsCaption = 'WHAT MOVES IT';
  static const String habitsWindow = '6 months';
  static const String habitNoChange = 'no change';

  /// `−1.0 y`, or `no change` for a habit that adds nothing.
  static String habitEffect(double? years) =>
      years == null || years == 0 ? habitNoChange : '${_signedTenths(years)} y';

  // Building.
  static const String wearCaption = 'DAYS WORN';
  static const String wearNeeds = 'Needs 30 days of wear.';

  static String wearCount(int worn, int of) => '$worn of $of';

  // Not enough data.
  static const String missingCaption = "WHAT'S MISSING";
  static const String fullDaysLabel = 'Full days worn';
  static const String sleepNightsLabel = 'Sleep nights';

  static String coverage(int n, int of) => '$n of $of';

  // Needs profile.
  static const String profileCaption = 'ADD TO PROFILE';
  static const String birthDateLabel = 'Birth date';
  static const String sexLabel = 'Sex';
  static const String addLabel = 'Add';
  static const String profileAges = 'For ages 20\u201379.';
  static const String openProfile = 'Open profile';

  /// `two quick adds`: how many profile fields the estimate still needs.
  static String quickAdds(int? missing) => switch (missing) {
    null || 0 => 'two quick adds',
    1 => 'one quick add',
    _ => '$missing quick adds',
  };

  // Failed.
  static const String failedTitle = "Couldn't load";
  static const String failedSubtitle = title;
  static const String nothingToShow = 'Nothing to show.';
  static const String checkConnection = 'check your connection';

  // Offline.
  static const String offlineTitle = "You're offline";

  static String savedCopy(String clock) => 'Saved copy$_dot$clock';

  // Info sheet.
  static const String younger = 'Younger';
  static const String yourAge = 'Your age';
  static const String older = 'Older';
  static const String whatItIs = 'WHAT IT IS';
  static const String whatItIsBody = 'An estimate from six habits.';
  static const String howItWorks = 'HOW IT WORKS';
  static const String howItWorksBody = 'Six months of wear, weekly.';
  static const String notMedical = 'Not a medical measure.';
  static const String gotIt = 'Got it';

  static const String _dot = ' \u00b7 ';
  static const String _minus = '\u2212';

  /// The true minus sign Pen uses before a negative effect.
  static String _signedTenths(double value) {
    final text = value.abs().toStringAsFixed(1);
    return value < 0 ? '$_minus$text' : text;
  }

  static DateTime? _date(String dayKey) {
    final parts = dayKey.split('-');
    if (parts.length < 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    return DateTime.utc(year, month, day);
  }

  static String _weekday(String dayKey) {
    final date = _date(dayKey);
    return date == null ? '' : DateFormat('EEE').format(date);
  }

  static String _weekdayFull(String dayKey) {
    final date = _date(dayKey);
    return date == null ? '' : DateFormat('EEEE').format(date);
  }

  static String _dayMonth(String dayKey) {
    final date = _date(dayKey);
    return date == null ? '' : DateFormat('d MMM').format(date);
  }

  /// The Sunday before [weekStart], the day the estimate arrived.
  static String? lastUpdate(String? weekStart) {
    final date = weekStart == null ? null : _date(weekStart);
    if (date == null) return null;
    return _key(date.subtract(const Duration(days: 1)));
  }

  static String _key(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
