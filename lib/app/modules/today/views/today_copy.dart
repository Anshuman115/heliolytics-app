import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/utils/display_format.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';

/// The words the Today screen puts around its numbers.
abstract final class TodayCopy {
  static const String recovery = 'RECOVERY';
  static const String sleep = 'SLEEP';
  static const String load = 'LOAD';
  static const String body = 'BODY';
  static const String stress = 'STRESS';
  static const String day = 'DAY';
  static const String allMetrics = 'All metrics';

  static const String today = 'Today';
  static const String activitiesCaption = 'ACTIVITIES';
  static const String good = 'Good';
  static const String fair = 'Fair';
  static const String low = 'Low';
  static const String allNormal = 'All normal';

  static const String tag = '+ tag';
  static const String edit = 'Edit';
  static const String allHidden = 'All hidden';
  static const String onlyRecoveryShows = 'Only Recovery shows.';
  static const String showCards = 'Show cards';
  static const String justTheNumber = 'just the number';
  static const String add = 'Add';
  static const String retryAction = 'Retry';
  static const String sync = 'Sync';
  static const String done = 'Done';
  static const String notWorn = 'Not worn';
  static const String noSession = 'No session';
  static const String sleepDeleted = 'Sleep deleted';
  static const String sleepDeletedNote = 'Can be restored';
  static const String sleepNotYet = 'Not yet';
  static const String sleepAfterWake = 'Shows after you wake';
  static const String noActivities = 'No activities';
  static const String autoDetectOn = 'Auto-detect is on';
  static const String stale = 'Stale';
  static const String staleNote = 'stale';
  static const String couldNotLoadBody = "Couldn't load body";
  static const String futureDaysDisabled = 'Future days disabled';

  // The pull, swipe and sync lines.
  static const String releaseToSync = 'Release to sync';
  static const String swipeHeader = 'Swipe header to change day';
  static const String syncFailed = 'Sync failed';
  static const String strapOutOfRange =
      'Strap out of range. Pull down to try again.';
  static const String syncDidNotFinish =
      'Sync did not finish. Pull down to try again.';

  /// `Syncing strap · 61%`.
  static String syncingStrap(int percent) =>
      'Syncing strap$separator$percent$percentSuffix';

  /// `Reading workouts · 3 of 16 · 12 pages`: the kind being read, its place
  /// in the list and the pages the strap confirmed. Before a kind is reached
  /// the line falls back to the run's own percentage.
  static String syncingRun(SyncRunSnapshot run) {
    final kind = run.kind;
    if (kind == null) return syncingStrap(run.progressPct);
    final head =
        'Reading ${kind.label.toLowerCase()}$separator'
        '${run.kindPosition} of ${run.kindTotal}';
    return run.pages == 0 ? head : '$head$separator${pages(run.pages)}';
  }

  /// `12 pages` in place of a percentage, or the percentage before a kind is
  /// reached. A total is not known during a read, so pages are the real unit.
  static String syncingUnits(SyncRunSnapshot run) =>
      run.kind == null ? '${run.progressPct}$percentSuffix' : pages(run.pages);

  /// `1 page` or `12 pages`.
  static String pages(int count) => count == 1 ? '1 page' : '$count pages';

  static const String trimp = 'TRIMP';
  static const String kcalSuffix = ' kcal';
  static const String stepsSuffix = ' steps';
  static const String percentSuffix = '%';
  static const String dash = '\u2014';
  static const String separator = ' \u00b7 ';
  static const String range = ' \u2013 ';

  static const String loading = 'Loading';
  static const String syncing = 'syncing';
  static const String ellipsis = '\u2026';

  // The recovery card's other states.
  static const String learning = 'Learning';
  static const String learningNote = 'learning you';
  static const String calibrating = 'Calibrating';
  static const String noScore = 'No score';
  static const String noScoreNote = 'no score';
  static const String noDataNote = 'no data';
  static const String baseline = 'Baseline';

  // The page's own states.
  static const String offline = 'Offline';
  static const String couldNotLoad = "Couldn't load today";
  static const String checkConnection = 'Check your connection.';
  static const String keyRefused = 'Refused';
  static const String keyRefusedBody =
      'The server refused the phone key. Check API_KEY in config.json.';
  static const String retry = 'Retry';
  static const String waitingForSync = 'WAITING FOR SYNC';
  static const String lastGoodDay = 'Last good day';
  static const String noDataYet = 'No data yet';
  static const String syncToFill = 'Sync to fill this day.';
  static const String syncNow = 'Sync now';
  static const String afterSync = 'AFTER SYNC';
  static const String previewSleep = 'Sleep';
  static const String previewRecovery = 'Recovery';
  static const String previewBody = 'Body';

  /// `3 of 14`: the learned nights of the baseline.
  static String baselineOf(int learned, int total) => '$learned of $total';

  /// `Baseline · 14 nights`.
  static String baselineNightsLine(int nights) =>
      '$baseline$separator$nights nights';

  /// `2 days`.
  static String days(int count) => count == 1 ? '1 day' : '$count days';

  /// `3 signals`: the readings behind the score that carried a value.
  static String signals(int count) =>
      count == 1 ? '1 signal' : '$count signals';

  /// `Not synced 2 days`.
  static String notSyncedDays(int count) => 'Not synced ${days(count)}';

  /// `Showing Sat 28`.
  static String showing(String day) => 'Showing $day';

  /// `2d ago`: how old the last sync is.
  static String daysAgo(int count) => '${count}d ago';

  /// `December 2026` for the calendar sheet's head.
  static String monthYear(DateTime month) =>
      DateFormat('MMMM yyyy').format(month);

  /// `M` for the calendar's weekday row.
  static String weekdayInitial(DateTime day) => DateFormat('EEEEE').format(day);

  /// `1` for a calendar cell.
  static String dayNumber(DateTime day) => '${day.day}';

  /// `3 cards`.
  static String cards(int count) => count == 1 ? '1 card' : '$count cards';

  static String off(int count) => '$count off';

  static String missing(int count) => '$count missing';

  static String kcal(int? value) => value == null
      ? '$dash$kcalSuffix'
      : '${formatStepCount(value)}$kcalSuffix';

  static String steps(int? value) => value == null
      ? '$dash$stepsSuffix'
      : '${formatStepCount(value)}$stepsSuffix';

  static String percent(int? value) =>
      value == null ? ellipsis : '$value$percentSuffix';

  static String loadValue(double? value) => formatLoad(value);

  /// The Load card's headline: the day's steps, or the dash.
  static String stepsValue(int? value) =>
      value == null ? dash : formatStepCount(value);
  static const String stepsUnit = 'steps';

  /// The Load card's small line: the training load with its unit.
  static String loadLine(double? value) => '${formatLoad(value)} $trimp';

  /// `6.0 km` under ten kilometres, `12 km` from there up; `mi` when the
  /// owner chose miles.
  static String distance(double metres) {
    final value = distanceInChosenUnit(metres / 1000);
    final digits = value < 10 ? 1 : 0;
    final shown = (value < 10 ? value : value.roundToDouble()).toStringAsFixed(
      digits,
    );
    return '$shown ${distanceUnitLabel()}';
  }

  static String minutes(int seconds) => '${seconds ~/ 60}m';

  /// `7h 46m`: the night's length with a two digit minute part.
  static String sleepDuration(int? mins) {
    if (mins == null) return dash;
    return '${mins ~/ 60}h ${(mins % 60).toString().padLeft(2, '0')}m';
  }

  /// The short name of each overnight vital.
  static String vitalLabel(String id) => switch (id) {
    'hrv' => 'HRV',
    'rhr' => 'RHR',
    'temp' => 'Temp',
    'breath' => 'Breath',
    'spo2' => 'SpO2',
    _ => id.toUpperCase(),
  };

  static String zone(StressZone zone) => switch (zone) {
    StressZone.low => low,
    StressZone.medium => 'Med',
    StressZone.high => 'High',
  };

  // The Evening layout.
  static const String windDown = 'WIND DOWN';
  static const String windDownValue = 'Wind down';
  static const String minuteShort = 'min';
  static const String toLightsOut = 'to lights out';
  static const String now = 'Now';
  static const String lightsOutNow = 'Lights out now';
  static const String stressToday = 'STRESS TODAY';
  static const String todayCaption = 'TODAY';
  static const String loadTile = 'Load';
  static const String stepsTile = 'Steps';
  static const String kcalTile = 'Kcal';
  static const String duringSleep = 'During sleep';
  static const String lastNight = 'LAST NIGHT';
  static const String sleepDebt = 'SLEEP DEBT';
  static const String behind = 'behind';
  static const String switchOff = 'Off';
  static const String switchOn = 'On';
  static const String light = 'LIGHT';
  static const String rem = 'REM';
  static const String deep = 'DEEP';
  static const String awake = 'AWAKE';
  static const String windDownNote = 'wind down';
  static const String catchUpNote = 'catch up';

  // The phone edges.
  static const String batteryLow = 'Battery low';
  static const String battery = 'Battery';
  static const String showingSavedDay = 'Showing your saved day.';

  // The Evening edges.
  static const String eveningCaption = 'EVENING';
  static const String gettingTonightReady = 'Getting tonight ready';
  static const String eveningUnavailable = 'Evening unavailable';
  static const String couldNotLoadDay = 'Could not load your day.';
  static const String noEveningData = 'No evening data';
  static const String tryLoadingAgain = 'Try loading your day again.';
  static const String quietTonight = 'Quiet tonight';
  static const String noDayDataYet = 'No day data yet.';
  static const String savedPlan = 'Saved plan';
  static const String lastPlanOnPhone = 'Last plan on this phone.';
  static const String plan = 'Plan';

  /// `Lights out · 22:45`: the saved plan's time on the offline Evening.
  static String lightsOutSaved(String time) => 'Lights out$separator$time';

  /// `Lights out 22:45`.
  static String lightsOut(String time) => 'Lights out $time';

  /// `95% efficient`, or the dash until the server sends a share.
  static String efficient(int? percent) =>
      percent == null ? dash : '$percent$percentSuffix efficient';

  /// `2 activities`.
  static String activities(int count) =>
      count == 1 ? '1 activity' : '$count activities';

  /// `Sleep 6h 02m` with `woke 4×` when the stage timeline knows the count.
  static String sleepLine(String duration, int? wake) {
    final base = 'Sleep $duration';
    return wake == null ? base : '$base${separator}woke $wake\u00d7';
  }

  /// `18 · calm`: the night's mean stress and its word.
  static String sleepStress(double? average, StressZone? zone) {
    if (average == null) return dash;
    return '${average.round()}$separator${calmWord(zone)}';
  }

  /// The stress words the Evening card uses; low reads `calm`.
  static String calmWord(StressZone? zone) => switch (zone) {
    StressZone.low => 'calm',
    StressZone.medium => 'medium',
    StressZone.high => 'high',
    null => dash,
  };

  /// `15% on the strap.`
  static String batteryLine(int? percent) => percent == null
      ? '$dash on the strap.'
      : '$percent$percentSuffix on the strap.';

  // The partial-day card and its explained sheet.
  static const String partialDay = 'Partial day';
  static const String why = 'Why';
  static const String partialCaps = 'PARTIAL DAY';
  static const String whatItLowers = 'WHAT IT LOWERS';
  static const String onlyWornTime =
      'Only worn time counts. Charging pauses them.';
  static const String whenPartial = 'WHEN A DAY COUNTS AS PARTIAL';
  static const String gotIt = 'Got it';
  static const String stepsChip = 'Steps';
  static const String caloriesChip = 'Calories';
  static const String energyChip = 'Energy';
  static const String chargingLabel = 'charging';
  static const String offLabel = 'off';

  /// `9h` or `9h 40m` for a minute count.
  static String hoursMinutes(int minutes) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return rest == 0 ? '${hours}h' : '${hours}h ${rest}m';
  }

  /// `Strap worn 9h of 13h so far`.
  static String partialWornSoFar(int wornMin, int spanMin) =>
      'Strap worn ${hoursMinutes(wornMin)} of ${hoursMinutes(spanMin)} so far';

  /// `Worn 9h of 13h`.
  static String partialWornTitle(int wornMin, int spanMin) =>
      'Worn ${hoursMinutes(wornMin)} of ${hoursMinutes(spanMin)}';

  /// `Worn under 10h of your day.`
  static String partialUnder(int thresholdMin) =>
      'Worn under ${hoursMinutes(thresholdMin)} of your day.';

  // The stuck-sync states.
  static const String onStrap = 'On strap';
  static const String keepNearPhone = 'Keep it near your phone.';
  static const String pullingLastNight = 'Pulling last night in.';
  static const String stillOnStrap = 'Still on strap';
  static const String syncingEllipsis = 'Syncing\u2026';
  static const String hangOn = 'hang on';
  static const String bodyThisMorning = 'BODY THIS MORNING';
  static const String waiting = 'Waiting';
  static const String notSyncedCaps = 'NOT SYNCED';
  static const String notSyncedChip = 'Not synced';
  static const String syncingChip = 'Syncing';
  static const String connectingChip = 'Connecting';
  static const String noStrapChip = 'No strap';
  static const String notConnectedChip = 'Not connected';
  static const String strapNotConnected = 'Strap not connected';
  static const String stepsCaption = 'STEPS';
  static const String recoveryCaption = 'RECOVERY';
  static const String lastNightCaption = 'LAST NIGHT';

  /// `Up to 09:40`.
  static String upTo(String time) => 'Up to $time';

  /// `Data since 09:40 still on strap.`
  static String dataSince(String time) => 'Data since $time still on strap.';

  /// `Last tried 07:42`.
  static String lastTried(String? time) => 'Last tried ${time ?? dash}';

  /// `Goal 10,000`.
  static String goalLine(int? goal) =>
      goal == null ? 'Goal $dash' : 'Goal ${formatStepCount(goal)}';

  /// `3h 40m` for a sync age chip.
  static String syncSpan(Duration? span) {
    if (span == null) return dash;
    final hours = span.inHours;
    final minutes = span.inMinutes % 60;
    if (hours == 0) return '${minutes}m';
    return minutes == 0 ? '${hours}h' : '${hours}h ${minutes}m';
  }

  /// `5 min ago`, `2h ago`, `3d ago` for the away chip.
  static String ago(Duration? ago) {
    if (ago == null) return notConnectedChip;
    final minutes = ago.inMinutes;
    if (minutes < 1) return 'just now';
    if (minutes < 60) return '$minutes min ago';
    if (ago.inHours < 24) return '${ago.inHours}h ago';
    return '${ago.inDays}d ago';
  }

  /// The recovery card's line under the last dots.
  static String usualStanding(String? verdictLabel) => switch (verdictLabel) {
    'Push' => 'Above your usual',
    'Rest' => 'Below your usual',
    _ => 'Near your usual',
  };

  /// `Charging 80%`.
  static String chargingPercent(int? percent) =>
      percent == null ? 'Charging' : 'Charging $percent$percentSuffix';

  static final NumberFormat _spaced = NumberFormat.decimalPattern();

  static String zoneReading(StressZone? zone, double? average) =>
      '${zone == null ? dash : TodayCopy.zone(zone)}$separator'
      '${average == null ? dash : _spaced.format(average.round())}';
}
