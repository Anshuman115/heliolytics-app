import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';

/// The words the Ready screen puts around its numbers.
abstract final class ReadyCopy {
  static const String none = 'None';
  static const String distance = 'Distance';
  static const String time = 'Time';
  static const String zone = 'Zone';
  static const String intervals = 'Intervals';

  static const String open = 'Open';
  static const String plan = 'Plan';
  static const String free = 'Free';
  static const String timed = 'Timed';
  static const String everyMinute = 'Every minute';
  static const String periods = 'Periods';
  static const String halves = 'Halves';
  static const String quarters = 'Quarters';

  static const String distanceGoal = 'DISTANCE GOAL';
  static const String timeGoal = 'TIME GOAL';
  static const String zoneGoal = 'ZONE GOAL';
  static const String edit = 'Edit';
  static const String intervalGoal = 'INTERVALS';
  static const String strengthGoal = 'PLAN';
  static const String timedGoal = 'TIMED';
  static const String gameGoal = 'PERIODS';
  static const String noGoal = 'NO GOAL';
  static const String everyMinuteGoal = 'EVERY MINUTE';
  static const String yourZones = 'Your zones';
  static const String countsUp = 'counts up';
  static const String justRun = 'Just run';
  static const String endsWhenStop = 'Ends when you stop it';
  static const String endsNear = 'Ends near';
  static const String strapBuzzesHalf = 'Strap buzzes each half and break';
  static const String oneBuzzEnd = 'One soft buzz at the end';

  static const String km = 'km';
  static const String min = 'min';
  static const String zones = 'zones';
  static const String rounds = 'rounds';
  static const String sets = 'sets';
  static const String seconds = 's';
  static const String separator = ' \u00b7 ';
  static const String rangeSeparator = '\u2013';
  static const String plus = '+';
  static const String times = '\u00d7';

  static const String lastTime = 'LAST TIME';

  static const List<String> missingFigures = [
    timeFigure,
    distanceFigure,
    averageBpmFigure,
  ];
  static const String saved = 'SAVED';
  static const String upToPlans = 'up to 10';

  static const String outdoor = 'Outdoor';
  static const String outdoorSub = "Route from your phone's GPS";
  static const String askToEnd = 'Ask to end when I stop';
  static const String askToEndSub = 'Buzz after 8 min still';

  static const String eachRep = 'Each rep';
  static const String rest = 'Rest';
  static const String restBetweenSets = 'Rest between sets';
  static const String trackSets = 'Track sets';
  static const String trackSetsSub = 'Count sets, time the rest';
  static const String logReps = 'Log reps and weight';
  static const String logRepsSub = 'Quick card after each set';
  static const String endRestEarly = 'End rest early';
  static const String endRestEarlySub = 'Once under 110 bpm';
  static const String warmUp = 'Warm up first';
  static const String warmUpSub = 'No timer until rounds start';
  static const String quietStrap = 'Quiet strap';
  static const String quietStrapSub = 'Only the end buzz';
  static const String work = 'Work';
  static const String roundEvery = 'Round every';
  static const String eachHalf = 'Each half';
  static const String eachQuarter = 'Each quarter';
  static const String eachPeriod = 'Each period';
  static const String breakTime = 'Break';
  static const String indoorSub = 'Treadmill \u00b7 no route';
  static const String distanceFromSteps = 'Distance from your steps';
  static const String save = 'Save';

  static const String tabata = 'Tabata';
  static const String fortyTwenty = '40 / 20';
  static const String custom = 'Custom';
  static const String strapNotConnected = 'Strap not connected';
  static const String strapSyncSub = 'Heart rate fills in after sync';
  static const String connect = 'Connect';
  static const String startAnyway = 'Start anyway';
  static const String plansFailed = "Plans didn't load";
  static const String plansFailedSub = 'Start with no goal';
  static const String retry = 'Retry';
  static const String offline = "You're offline";
  static const String offlineSub = 'Plans saved on this phone';
  static const String locationOffTitle = 'Location is off';
  static const String locationOffBannerSub = 'No route or GPS distance';
  static const String turnOn = 'Turn on';
  static const String locationOffSub = 'Location is off';
  static const String loadingPlans = 'loading plans';
  static const String notLoaded = 'not loaded';
  static const String saveIntervals = 'Save intervals';
  static const String name = 'Name';
  static const String upToTenKept = 'Up to ten kept \u00b7 find them here';
  static const String notSaved = 'Not saved \u00b7 check your connection';
  static String planLimit(int limit) =>
      'You already have $limit saved plans. Delete one to save this.';
  static String strapBatteryLow(int percent) => 'Strap battery $percent%';
  static const String strapBatterySub =
      'Charge it first or it may stop mid-workout.';
  static const String tryAgain = 'Try again';
  static const String saving = 'Saving';
  static const String intervalsSaved = 'Intervals saved';
  static const String phoneInBag = 'phone can stay in your bag';
  static const String treadmillToday = 'treadmill today';
  static const String breatheSlow = 'breathe slow';
  static const String noStrap = 'No strap';
  static const String empty = '\u2014';

  static const String timeFigure = 'Time';
  static const String distanceFigure = 'Distance';
  static const String paceFigure = 'Avg pace';
  static const String averageBpmFigure = 'Avg bpm';
  static const String peakBpmFigure = 'Peak bpm';
  static const String lowBpmFigure = 'Low bpm';
  static const String caloriesFigure = 'Active kcal';
  static const String setsFigure = 'Sets';
  static const String roundsFigure = 'Rounds';

  static String goalLabel(DistanceGoal goal) => switch (goal) {
    DistanceGoal.none => none,
    DistanceGoal.distance => distance,
    DistanceGoal.time => time,
    DistanceGoal.zone => zone,
    DistanceGoal.intervals => intervals,
  };

  static String goalCaption(DistanceGoal goal) => switch (goal) {
    DistanceGoal.none => noGoal,
    DistanceGoal.distance => distanceGoal,
    DistanceGoal.time => timeGoal,
    DistanceGoal.zone => zoneGoal,
    DistanceGoal.intervals => intervalGoal,
  };

  static String strengthModeLabel(StrengthMode mode) => switch (mode) {
    StrengthMode.open => open,
    StrengthMode.plan => plan,
  };

  static String hiitModeLabel(HiitMode mode) => switch (mode) {
    HiitMode.free => free,
    HiitMode.timed => timed,
    HiitMode.everyMinute => everyMinute,
  };

  static String hiitPresetLabel(HiitPreset preset) => switch (preset) {
    HiitPreset.tabata => tabata,
    HiitPreset.fortyTwenty => fortyTwenty,
    HiitPreset.custom => custom,
  };

  static String gameModeLabel(GameMode mode) => switch (mode) {
    GameMode.free => free,
    GameMode.periods => periods,
  };

  static String splitLabel(PeriodSplit split) => switch (split) {
    PeriodSplit.halves => halves,
    PeriodSplit.quarters => quarters,
    PeriodSplit.periods => periods,
  };

  static String mindModeLabel(MindBodyMode mode) => switch (mode) {
    MindBodyMode.open => open,
    MindBodyMode.time => time,
  };

  /// The distance the goal buzzes at, e.g. `5` for 5 km.
  static String goalDistance(int? meters) {
    final value = (meters ?? 0) / 1000;
    final rounded = value.toStringAsFixed(1);
    return rounded.endsWith('.0')
        ? rounded.substring(0, rounded.length - 2)
        : rounded;
  }

  static String halfwayAndGoal(int? meters) =>
      'A buzz at halfway and ${goalDistance(meters)} km';

  static const String buzzHalfway = 'A buzz at halfway';
  static const String buzzDrift = 'A buzz if you drift';

  static String aboutPace(int minutes) => 'About $minutes min at your pace';

  static String endsAbout(String time) => 'Ends about $time';

  static String keepBpm(int low, int high) => 'Keep $low to $high bpm';

  static const String buzzEachRepOnly = 'Buzz each rep';

  static String buzzEachRep(String totalKm) =>
      'Buzz each rep$separator$totalKm km total';

  static String zoneName(int zone) => 'Z$zone';

  static String zoneRange(int low, int high, {bool open = false}) =>
      open ? '$low$plus' : '$low$rangeSeparator$high';

  static String kmValue(double? meters) {
    if (meters == null) return empty;
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  static String? figValue(LastTimeFigure figure, ReadyController controller) {
    return switch (figure) {
      LastTimeFigure.time =>
        controller.lastDurationSec == null
            ? null
            : formatClockDuration(controller.lastDurationSec!),
      LastTimeFigure.distance =>
        controller.lastDistanceM == null
            ? null
            : kmValue(controller.lastDistanceM),
      LastTimeFigure.pace =>
        controller.lastPaceSecPerKm == null
            ? null
            : _pace(controller.lastPaceSecPerKm),
      LastTimeFigure.averageBpm => controller.lastAverageBpm?.toString(),
      LastTimeFigure.peakBpm => controller.lastPeakBpm?.toString(),
      LastTimeFigure.lowBpm => controller.lastLowBpm?.toString(),
      LastTimeFigure.calories => controller.lastCalories?.toString(),
      LastTimeFigure.sets => controller.lastSets?.toString(),
      LastTimeFigure.rounds => controller.lastRounds?.toString(),
    };
  }

  static String figureLabel(LastTimeFigure figure) => switch (figure) {
    LastTimeFigure.time => timeFigure,
    LastTimeFigure.distance => distanceFigure,
    LastTimeFigure.pace => paceFigure,
    LastTimeFigure.averageBpm => averageBpmFigure,
    LastTimeFigure.peakBpm => peakBpmFigure,
    LastTimeFigure.lowBpm => lowBpmFigure,
    LastTimeFigure.calories => caloriesFigure,
    LastTimeFigure.sets => setsFigure,
    LastTimeFigure.rounds => roundsFigure,
  };

  static String timedLine(int workSec, int restSec, int totalSec) =>
      '$workSec s on, $restSec s off$separator${(totalSec / 60).round()} min';

  static String newRoundEvery(String clock) => 'A new round every $clock';

  static String savedOfLimit(int saved, int limit) => '$saved of $limit';

  static String planSummary(int reps, int meters, int restSec) =>
      '$reps $times $meters m$separator$restSec $seconds rest';

  static String gamePeriodsUnit(int periodMin) => '$times $periodMin $min';

  static String strapBuzzes(PeriodSplit split) => switch (split) {
    PeriodSplit.halves => strapBuzzesHalf,
    PeriodSplit.quarters => 'Strap buzzes each quarter and break',
    PeriodSplit.periods => 'Strap buzzes each period and break',
  };

  static String weekday(DateTime startedAt) =>
      DateFormat('EEE').format(istWallClock(startedAt));

  static String fullWeekday(DateTime startedAt) =>
      DateFormat('EEEE').format(istWallClock(startedAt));

  static String dateLabel(DateTime startedAt) =>
      DateFormat('EEE d MMM').format(istWallClock(startedAt));

  static String beatWeekday(DateTime? startedAt) {
    if (startedAt == null) return empty;
    return 'beat ${fullWeekday(startedAt).toLowerCase()}?';
  }

  static String startLabel(
    Sport sport,
    DistanceGoal goal, {
    bool outdoor = true,
  }) {
    if (goal == DistanceGoal.intervals) return 'Start intervals';
    if (sport.id == 'hiit') return 'Start HIIT';
    return switch (sport.id) {
      'run' => outdoor ? 'Start run' : 'Start treadmill run',
      'trail_run' => 'Start trail run',
      'walk' || 'indoor_walk' || 'dog_walking' => 'Start walk',
      'hike' || 'mountain_hike' => 'Start hike',
      'outdoor_cycling' => 'Start outdoor ride',
      'indoor_cycling' || 'spin_bike' => 'Start ride',
      'treadmill' => 'Start treadmill run',
      'rowing_machine' => 'Start rowing',
      'open_water_swim' || 'pool_swim' => 'Start swim',
      _ => 'Start ${sport.name.toLowerCase()}',
    };
  }

  static String _pace(int? seconds) =>
      seconds == null ? empty : formatClockDuration(seconds);
}
