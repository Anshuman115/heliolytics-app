/// The words the Trends frames put around their numbers.
abstract final class TrendsCopy {
  // The Recovery year frame.

  static const String yearCaption = 'AVERAGE · 12 MONTHS';

  /// The year frame's caption when some weeks have no value.
  static String yearSparseCaption(int weeks, int total) =>
      'AVERAGE · $weeks OF $total WEEKS';

  static String yearRange(String low, String high) =>
      'Weekly averages ran $low to $high.';

  static const String goodWeeks = 'Good weeks';
  static const String fair = 'Fair';
  static const String low = 'Low';

  // The Recovery year failed frame.

  static const String failedTitle = "Couldn't load";
  static const String failedSubtitle = 'The last 12 months';
  static const String nothingToShow = 'Nothing to show.';
  static const String checkConnection = 'check your connection';
  static const String retry = 'Retry';

  // The Recovery year saved copy frame.

  static const String offlineTitle = "You're offline";
  static const String savedCopy = 'saved copy';

  static String offlineSubtitle(String? time) =>
      time == null ? 'Saved copy' : 'Saved copy · $time';
}
