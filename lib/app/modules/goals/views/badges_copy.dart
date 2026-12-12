import 'package:heliolytics/app/data/models/rewards.dart';

/// The words the Badges page puts around its numbers.
abstract final class BadgesCopy {
  static const String title = 'All badges';
  static const String separator = ' \u00b7 ';
  static const String earned = 'Earned';
  static const String close = 'Close';
  static const String locked = 'Locked';
  static const String done = 'Done';

  static const String noteJustEarned = 'one more dot';
  static const String noteLoading = 'counting dots';
  static const String noteFailed = 'nothing is lost';

  static const String failedTitle = "Badges didn't load";
  static const String failedBody = "The API didn't answer. Try again.";
  static const String tryAgain = 'Try again';

  static const String notEarnedYet = 'not earned yet';

  /// `of 24 earned`.
  static String heroLine(int total) => 'of $total earned';

  /// `FIRSTS`.
  static String groupTitle(BadgeGroup group) => switch (group) {
    BadgeGroup.firsts => 'FIRSTS',
    BadgeGroup.milestones => 'MILESTONES',
    BadgeGroup.streaks => 'STREAKS',
  };

  /// `6 of 12`.
  static String groupCount(int earned, int total) => '$earned of $total';

  /// `64 of 100 · not earned yet`.
  static String notEarned(int? have, int? need) => have == null || need == null
      ? notEarnedYet
      : '$have of $need$separator$notEarnedYet';

  /// `New badge · First 10 km run`.
  static String toast(String name) => 'New badge$separator$name';
}
