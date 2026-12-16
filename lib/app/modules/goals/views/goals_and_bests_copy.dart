import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/utils/display_format.dart';
import 'package:heliolytics/app/data/models/rewards.dart';

/// The words the Goals and bests page draws around its values.
abstract final class GoalsAndBestsCopy {
  static const String title = 'Goals and bests';
  static const String thisWeek = 'THIS WEEK';
  static const String weeksInARow = 'WEEKS IN A ROW';
  static const String personalBests = 'PERSONAL BESTS';
  static const String nextBadge = 'NEXT BADGE';
  static const String badges = 'BADGES';

  static const String goalMet = 'Goal met';
  static const String noneYet = 'None yet';
  static const String notSetYet = 'Not set yet';
  static const String everyBest = '6 of 6 set';
  static const String distanceNote = 'Distance needs phone GPS';
  static const String allBadges = 'All badges';

  static const String goals = 'Goals';
  static const String lastWeek = 'Last week';
  static const String recap = 'Recap';
  static const String celebrations = 'Celebrations';
  static const String on = 'On';
  static const String notSet = 'Not set';

  static const String noteEmpty = 'everything to go for';
  static const String noteLoading = 'counting dots';
  static const String noteFailed = 'your bests are safe';
  static const String noteOffline = 'last known bests';

  static const String failedTitle = "Bests didn't load";
  static const String failedBody = "The API didn't answer. Try again.";
  static const String tryAgain = 'Try again';
  static const String offlineTitle = 'Offline';
  static const String retry = 'Retry';

  static const String personalBest = 'PERSONAL BEST';
  static const String done = 'Done';
  static const String carryPhone = 'Carry your phone on runs';

  static const String aboutTitle = 'Goals and bests';
  static const String aboutWorkouts = 'Workouts of 10 min or more';
  static const String aboutTwoADay = 'Two a day at most';
  static const String aboutDistance = 'Distance bests need phone GPS';
  static const String aboutBadges = 'Badges never expire';
  static const String gotIt = 'Got it';

  static const List<String> dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  static const int bestsTotal = 6;
  static const int weekDays = 7;
  static const int streakWeeks = 12;

  /// `1 to go`, or `Goal met` when the week's goal is reached.
  static String toGo(int left) => left == 0 ? goalMet : '$left to go';

  /// `of 4 workouts`.
  static String ofWorkouts(int goal) => 'of $goal workouts';

  /// `4 a week`.
  static String workoutsAWeek(int goal) => '$goal a week';

  /// `best 9`.
  static String best(int weeks) => 'best $weeks';

  /// `6 weeks`, `1 week`, or `None yet`.
  static String weeks(int weeks) =>
      weeks == 0 ? noneYet : (weeks == 1 ? '1 week' : '$weeks weeks');

  /// `5 of 6 set`.
  static String bestsSet(int set) => '$set of $bestsTotal set';

  /// `50 workouts`.
  static String badgeName(NextBadge badge) =>
      '${badge.need}${badge.unit == null ? '' : ' ${badge.unit}'}';

  /// `42 of 50 done`.
  static String badgeDone(int have, int need) => '$have of $need done';

  /// `9 of 24 earned`.
  static String earned(int earned, int total) => '$earned of $total earned';

  /// `Showing Sunday's numbers`.
  static String showingCopy(DateTime at) =>
      "Showing ${_weekday.format(at)}'s numbers";

  static const String fastest1Km = 'FASTEST 1 KM';
  static const String fastest5Km = 'FASTEST 5 KM';
  static const String fastest10Km = 'FASTEST 10 KM';
  static const String longestRun = 'LONGEST RUN';
  static const String heaviestLift = 'HEAVIEST LIFT';
  static const String mostSteps = 'MOST STEPS';

  static String bestLabel(BestKind kind) => switch (kind) {
    BestKind.fastest1k => fastest1Km,
    BestKind.fastest5k => fastest5Km,
    BestKind.fastest10k => fastest10Km,
    BestKind.longestRun => longestRun,
    BestKind.heaviestLift => heaviestLift,
    BestKind.mostSteps => mostSteps,
  };

  /// The best's name as its sheet writes it: `Fastest 5 km`.
  static String bestName(BestKind kind) => switch (kind) {
    BestKind.fastest1k => 'Fastest 1 km',
    BestKind.fastest5k => 'Fastest 5 km',
    BestKind.fastest10k => 'Fastest 10 km',
    BestKind.longestRun => 'Longest run',
    BestKind.heaviestLift => 'Heaviest lift',
    BestKind.mostSteps => 'Most steps',
  };

  /// The day and the served label under a best's value: `12 Nov · morning run`.
  static String bestMoment(PersonalBest best) {
    final day = bestDay(best.dayKey);
    final label = best.label;
    if (day.isEmpty) return label ?? '';
    if (label == null || label.isEmpty) return day;
    return '$day \u00b7 $label';
  }

  /// A best in its tile's own shape: `4:58`, `8.2 km`, `80 kg`, `18,420`.
  static String bestValue(int value, String? unit) => switch (unit) {
    's' => _time(value),
    'm' =>
      '${_trimKilometres(distanceInChosenUnit(value / 1000))} '
          '${distanceUnitLabel()}',
    'kg' => displayWeight(value.toDouble()),
    _ => _grouped.format(value),
  };

  /// The day under a best: `2 Dec`.
  static String bestDay(String? dayKey) {
    if (dayKey == null) return '';
    final day = DateTime.tryParse(dayKey);
    return day == null ? '' : _dayMonth.format(day);
  }

  static final NumberFormat _grouped = NumberFormat.decimalPattern('en_US');
  static final DateFormat _dayMonth = DateFormat('d MMM', 'en_US');
  static final DateFormat _weekday = DateFormat('EEEE', 'en_US');
  static final NumberFormat _oneDecimal = NumberFormat('0.0', 'en_US');

  /// `4:58` from 298 seconds.
  static String _time(int seconds) {
    final minutes = seconds ~/ 60;
    final rest = seconds % 60;
    return '$minutes:${rest.toString().padLeft(2, '0')}';
  }

  /// `8.2` from 8200 metres, `10` from 10000.
  static String _trimKilometres(double kilometres) =>
      kilometres == kilometres.roundToDouble()
      ? '${kilometres.round()}'
      : _oneDecimal.format(kilometres);
}
