import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/routes/release_hidden.dart';

/// Every word and number format on the Health metrics › Energy and Steps
/// rows. OpenPencil's frames for `health-metrics/energy` and `health-metrics/steps`
/// carry the text; the controllers carry the numbers and the rules.
abstract final class HealthMetricsCopy {
  static const String back = 'Back';
  static const String close = 'Close';
  static const String previousDayLabel = 'Previous day';
  static const String nextDayLabel = 'Next day';
  static const String previousMetric = 'Previous metric';
  static const String nextMetric = 'Next metric';
  static const String pageTitle = 'Trends';

  /// The dot the captions and the day header join their parts with.
  static const String dot = ' \u00b7 ';

  /// The thin angle quotes around the day in the header.
  static const String dayOpen = '\u2039 ';
  static const String dayClose = ' \u203A';

  /// The battery fraction after the energy number.
  static const String ofHundred = '/100';

  // Top bar statuses.
  static const String statusThirtyDays = '30 days';
  static const String statusSyncing = 'syncing';
  static const String statusSyncError = 'sync error';
  static const String statusOffline = 'offline';
  static const String statusLearning = 'learning';

  // Metric switcher: this row plus the two neighbours OpenPencil draws beside it.
  static const List<String> energySwitcher = ['Recovery', 'Energy', 'Sleep'];
  static const List<String> stepsSwitcher = ['Calories', 'Steps', 'Distance'];
  static const List<String> floorsSwitcher = ['Calories', 'Floors', 'Distance'];
  static const int switcherSelected = 1;

  /// The switcher positions of the neighbour on each side of the selected chip.
  static const int switcherPrevious = 0;
  static const int switcherNext = 2;

  static const List<String> periods = ['Day', 'W', 'M', '6M', 'Y'];

  /// `30 NOV`, a day key as a range's end label; the key itself when it
  /// cannot be read.
  static String shortDate(String dayKey) =>
      _dateText(dayKey, DateFormat('d MMM'));

  /// `NOV 2026`, a day key as a year range's end label.
  static String monthYear(String dayKey) =>
      _dateText(dayKey, DateFormat('MMM yyyy'));

  static String _dateText(String dayKey, DateFormat format) {
    try {
      return format.format(dayKeyToDate(dayKey)).toUpperCase();
    } on FormatException {
      return dayKey;
    }
  }

  /// `24 NOV \u2013 30 NOV`, the span a range page shows.
  static String dateSpan(String from, String to) => '$from \u2013 $to';

  // Range pages (W, M, 6M, Y).
  static const String lastSixMonths = 'LAST 6 MONTHS';
  static const String lastTwelveMonths = 'LAST 12 MONTHS';
  static const String byWeek = 'BY WEEK';
  static const String avgPerDay = 'avg a day';

  /// `5 of 7 days`, the days in the range that have a reading.
  static String daysCount(int withData, int total) =>
      '$withData of $total days';

  static const String gapsDays = 'Blank bars are days with no steps counted.';
  static const String gapsReadings = 'Blank bars are days with no reading.';
  static const String gapsWeeks =
      'Weekly average of the days with steps. Blank bars are weeks with none.';

  // Hero captions.
  static const String energyLabel = 'ENERGY';
  static const String stepsLabel = 'STEPS';
  static const String floorsLabel = 'FLOORS';
  static const String nowLabel = 'NOW';
  static const String atLabel = 'AT';
  static const String byLabel = 'BY';
  static const String todayLabel = 'TODAY';

  static String energyCaption(String? clock) =>
      clock == null ? energyLabel : '$energyLabel$dot$nowLabel $clock';

  static String energySavedCaption(String? clock) =>
      clock == null ? energyLabel : '$energyLabel$dot$atLabel $clock';

  static String stepsCaption(String? clock) =>
      clock == null ? stepsLabel : '$stepsLabel$dot$byLabel $clock';

  static String stepsSavedCaption(String? clock) =>
      clock == null ? stepsLabel : '$stepsLabel$dot$atLabel $clock';

  static String stepsTodayCaption() => '$stepsLabel$dot$todayLabel';

  /// `STEPS \u00b7 LAST 7 DAYS`, the caption of a range page.
  static String stepsRangeCaption(String span) => '$stepsLabel$dot$span';

  static String floorsCaption(String? clock) =>
      clock == null ? floorsLabel : '$floorsLabel$dot$byLabel $clock';

  /// The unit beside the floors number.
  static const String floorsUnit = 'floors';

  static String dayHeader(String dayLabel) => '$dayOpen$dayLabel$dayClose';

  // Energy chips.
  static const String chipGood = 'Good';
  static const String chipRunningLow = 'Running low';
  static const String chipLearning = 'Learning';

  // Steps chips.
  static const String chipGoalMet = 'Goal met';
  static const String chipAhead = 'Ahead';
  static const String chipBehindUsual = 'Behind usual';
  static const String chipNoSteps = 'No steps';

  // Energy chart.
  static const String chartToday = 'TODAY';
  static const String asleep = 'Asleep';
  static const String energy = 'Energy';
  static const List<String> axisHours = ['00', '06', '12', '18', '24'];

  // The three signal tiles under the energy curve.
  static const String recharged = 'Recharged';
  static const String drained = 'Drained';
  static const String atWaking = 'At waking';

  // The 30-day strips.
  static const String lastThirtyDays = 'LAST 30 DAYS';
  static const String legendFull = 'Full';
  static const String legendSome = 'Some';
  static const String legendLow = 'Low';
  static const String legendMet = 'Met';
  static const String legendClose = 'Close';

  // Energy first night.
  static const String afterFirstNight = 'After your first night';
  static const String sleepFillsIt = 'Sleep is what fills it.';
  static const String learningYou = 'learning you';

  // Breakdown sheet.
  static const String whereItWent = 'Where it went';
  static const String rechargedHead = 'RECHARGED';
  static const String drainedHead = 'DRAINED';
  static const String sleepPart = 'Sleep';
  static const String calmRestPart = 'Calm rest';
  static const String movementPart = 'Movement';
  static const String stressPart = 'Stress';
  static const String awakePart = 'Awake';
  static const String mostlyPrefix = 'Mostly ';

  // Notices.
  static const String energyUnavailable = 'Energy unavailable';
  static const String stepsUnavailable = 'Steps unavailable';
  static const String noAnswer = 'No answer from the cloud';
  static const String retry = 'Retry';
  static const String nothingToShow = 'Nothing to show';
  static const String tryAgain = 'Try again in a moment.';
  static const String cloudIsQuiet = 'cloud is quiet';
  static const String offlineTitle = "You're offline";
  static const String showingSyncPrefix = 'Showing the ';
  static const String showingSyncSuffix = ' sync';
  static const String lastSeenPrefix = 'last seen ';

  // Floors body.
  static const String flatDay = 'flat day';
  static const String noFloorsRecorded = 'No floors counted yet';
  static const String floorsUnavailable = 'Floors unavailable';

  static String floorsCount(int floors) => _thousands(floors);

  /// `12 of 10`, the day's total against its goal.
  static String floorsOfGoal(int total, int goal) =>
      '${_thousands(total)} of ${_thousands(goal)}';

  // Steps body.
  static const String noStepsRecorded = 'No steps recorded';
  static const String wearStrap = 'Wear the strap to count them.';
  static const String byTheHour = 'BY THE HOUR';
  static const String usualByNowPrefix = 'Usual by now ';
  static const String metAtPrefix = 'Met at ';
  static const String ofGoalSuffix = '% of goal';

  static String goalLabel(int goal) => 'Goal ${_thousands(goal)}';

  static String usualByNowLabel(int steps) =>
      '$usualByNowPrefix${_thousands(steps)}';

  static String metAtLabel(String clock) => '$metAtPrefix$clock';

  static String percentOfGoal(int percent) => '$percent$ofGoalSuffix';

  static String showingSync(String clock) =>
      '$showingSyncPrefix$clock$showingSyncSuffix';

  static String lastSeen(String clock) => '$lastSeenPrefix$clock';

  /// `7,480`: the thousands separator OpenPencil writes on step counts.
  static String stepsCount(int steps) => _thousands(steps);

  /// `+54`, the plus sign OpenPencil keeps on a recharge figure.
  static String signed(int value) =>
      value >= 0 ? '+$value' : '\u2212${value.abs()}';

  /// `−26`, the minus sign OpenPencil uses for a drain figure.
  static String signedDown(int value) => '\u2212${value.abs()}';

  // Heart points and Active minutes.
  static const List<String> heartPointsSwitcher = [
    'Steps',
    'Heart pts',
    'Active min',
  ];
  static const List<String> activeMinutesSwitcher = [
    'Heart pts',
    'Active min',
    'VO2 max',
  ];

  /// The week tab the two rows open on; the day tab sits left of it.
  static const int periodWeek = 1;
  static const int periodDay = 0;

  static const String heartPointsLabel = 'HEART POINTS';
  static const String activeMinutesLabel = 'ACTIVE MIN';
  static const String lastSevenDays = 'LAST 7 DAYS';
  static const String pts = 'pts';
  static const String min = 'min';
  static const String byDay = 'BY DAY';

  /// The chart legends: the two parts of an active minute bar, in the week
  /// strip and in the day's hours.
  static const String moderatePart = 'Moderate';
  static const String vigorousTwiceLabel = 'Vigorous \u00d72';
  static const String briskPart = 'Brisk';
  static const String hardTwiceLabel = 'Hard \u00d72';

  static const String hardMinutesCountTwice = 'Hard minutes count twice';
  static const String noPointsInSevenDays = 'No points in 7 days';
  static const String raiseHeartRate = 'Raise your heart rate to earn.';
  static const String noActiveMinutes = 'No active minutes';
  static const String moveToEarn = 'Move to earn them.';
  static const String chipAimMet = 'Aim met';
  static const String pointsUnavailable = 'Points unavailable';
  static const String minutesUnavailable = 'Minutes unavailable';

  // The sources sheet.
  static const String sourcesTitle = 'Sources';
  static const String harderMinutesEarnMore = 'Harder minutes earn more';
  static const String gotIt = 'Got it';
  static const String briskFigure = 'BRISK';
  static const String hardFigure = 'HARD';
  static const String fromHrFigure = 'FROM HR';

  /// `86 · LAST 7 DAYS`, the week hero's caption.
  static String weekCaption(String label) => '$label$dot$lastSevenDays';

  static String todayCaption(String label) => '$label$dot$todayLabel';

  /// `HEART POINTS · AT 09:40`, the saved copy's caption.
  static String savedCaption(String label, String? clock) =>
      clock == null ? label : '$label$dot$atLabel $clock';

  /// `14 to go`, the points or minutes still needed for the aim.
  static String toGo(int gap) => '$gap to go';

  /// `Aim 100`, the chip on a week with nothing to measure yet.
  static String aimChip(int aim) => 'Aim $aim';

  /// `Aim 100 a week`, the chart's scale label.
  static String aimLabel(int aim) => 'Aim $aim a week';

  /// `86 of 100`, the week's progress.
  static String of(int total, int aim) => '$total of $aim';

  /// `Met on Sunday`.
  static String metOn(String weekday) => 'Met on $weekday';

  /// `Tue's 12 drop off tomorrow`.
  static String dropOff(String weekday, int points) =>
      "$weekday's $points drop off tomorrow";

  /// `9 hard`, the day detail's vigorous chip.
  static String hardChip(int minutes) => '$minutes hard';

  /// `14 min`, a figure tile's value.
  static String minutesValue(int minutes) => '$minutes $min';

  /// `Aim for 100 every week`, the sources sheet's second line.
  static String aimEveryWeek(int aim) => 'Aim for $aim every week';

  /// The saved copy is drawn lighter than a live read.
  static const double cachedFade = 0.5;

  static String get dash => '\u2014';

  static final NumberFormat _grouped = NumberFormat.decimalPattern('en_US');

  static String _thousands(int value) => _grouped.format(value);
}

/// Every word and number format on the Health metrics › On your feet row.
/// OpenPencil's frames for `health-metrics/on-your-feet` carry the text; the
/// controller carries the numbers and the rules.
abstract final class OnYourFeetCopy {
  /// The metric switcher: this row and the two neighbours OpenPencil draws.
  /// Distance stands in for VO2 max while that page is hidden.
  static List<String> get switcher => [
    'Floors',
    'On your feet',
    if (releaseHidden(Routes.healthVo2Max)) 'Distance' else 'VO2 max',
  ];

  static const String caption = 'TODAY';
  static const String unit = 'on your feet';
  static const String chipLongSit = 'Long sit';

  // The four posture rows under the chart.
  static const String rowWalking = 'Walking';
  static const String rowStanding = 'Standing';
  static const String rowRunning = 'Running';
  static const String rowSitting = 'Sitting';

  // The chart legend.
  static const String legendRun = 'Run';
  static const String legendWalk = 'Walk';
  static const String legendStand = 'Stand';
  static const String legendSit = 'Sit';

  static const String unavailable = 'On your feet unavailable';
  static const String empty = 'No posture data yet';

  static const String longestSitPrefix = 'Longest sit ';
  static const String offWristPrefix = 'Off wrist ';

  /// `9h 40m`, `6h 05m`, `12m`, `0m`: the durations OpenPencil writes.
  static String duration(int minutes) {
    if (minutes < 60) return '${minutes}m';
    final hours = minutes ~/ 60;
    final rest = (minutes % 60).toString().padLeft(2, '0');
    return '${hours}h ${rest}m';
  }

  static String longestSit(String duration, String clock) =>
      '$longestSitPrefix$duration${HealthMetricsCopy.dot}$clock';

  static String offWrist(String start, String end) =>
      '$offWristPrefix$start-$end';
}
