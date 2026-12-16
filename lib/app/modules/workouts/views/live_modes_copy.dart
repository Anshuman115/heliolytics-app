import 'package:heliolytics/app/core/utils/display_format.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_modes_controller.dart';

/// The words the Live · modes screen puts around its numbers.
abstract final class LiveModesCopy {
  static const String separator = ' \u00b7 ';
  static const String percent = '%';

  static const String rec = 'REC';
  static const String restChip = 'REST';
  static const String workChip = 'WORK';
  static const String pausedChip = 'PAUSED';

  static const String strap = 'Strap';
  static const String strapAway = 'Strap away';
  static const String gps = 'GPS';
  static const String noGpsIndoors = 'no GPS indoors';
  static const String quietStrap = 'quiet strap';
  static const String tabata = 'Tabata';
  static const String fortyTwenty = '40/20';
  static const String customPreset = 'Custom';

  static const String toGo = 'M TO GO';
  static const String heartRate = 'HEART RATE';
  static const String targetZone = 'TARGET ZONE';
  static const String zonePrefix = 'Zone ';
  static const String inZone = 'IN ZONE';
  static const String reps = 'REPS';
  static const String sets = 'SETS';
  static const String setClock = 'SET CLOCK';
  static const String round = 'ROUND';
  static const String peakEachRound = 'PEAK EACH ROUND';
  static const String effort = 'EFFORT';
  static const String restLeft = 'REST LEFT';
  static const String timeCaption = 'TIME';
  static const String timeOf = 'TIME \u00b7 OF';
  static const String workSeconds = 'WORK \u00b7 SECONDS LEFT';
  static const String restSeconds = 'REST \u00b7 SECONDS LEFT';
  static const String then = 'THEN';
  static const String leftIn = 'LEFT IN';

  static const String thenRestLabel = 'Then rest';
  static const String repAvg = 'Rep avg';
  static const String km = 'Km';
  static const String time = 'Time';
  static const String avgHr = 'Avg HR';
  static const String kcal = 'kcal';
  static const String peak = 'Peak';
  static const String hard = 'Hard';
  static const String steps = 'Steps';

  static const String of = 'of';
  static const String min = 'min';
  static const String bpm = 'bpm';
  static const String seconds = 's';
  static const String metresUnit = 'm';
  static const String kg = 'kg';

  static const String next = 'NEXT';
  static const String restAfter = 'REST';
  static const String restAfterTail = 'AFTER';
  static const String plus30 = '+30 s';
  static const String startSet = 'Start set';
  static const String setDone = 'Set done';
  static const String skipRest = 'Skip rest';
  static const String skip = 'Skip';
  static const String pause = 'Pause';
  static const String resume = 'Resume';
  static const String holdToStop = 'Hold to stop';
  static const String lap = 'Lap';
  static const String endHalf = 'End half';
  static const String endQuarter = 'End quarter';
  static const String endPeriod = 'End period';

  static const String screenDims = 'Screen dims in 10 s';
  static const String tapToLightUp = 'Tap to light up';
  static const String phoneCanStay = 'Phone can stay in bag';

  static const String strapNotConnected = 'Strap not connected';
  static const String recordingGoesOn = 'Recording goes on';
  static const String retry = 'Retry';
  static const String heartRatePaused = 'HEART RATE PAUSED';
  static const String missedMinutes = 'Missed minutes sync from strap';

  static const String fromLastSet = 'From your last set';
  static const String repsLabel = 'Reps';
  static const String weight = 'Weight';
  static const String save = 'Save';

  static const String empty = '\u2014';

  /// The top row chip: the workout state in one word.
  static String chip(LiveModesState state, {required bool paused}) {
    if (paused) return pausedChip;
    return switch (state) {
      LiveModesState.strengthRest => restChip,
      LiveModesState.hiit => workChip,
      _ => rec,
    };
  }

  static bool chipIsAccent(LiveModesState state, {required bool paused}) =>
      !paused && state != LiveModesState.strengthRest;

  /// The strap line under the sport name.
  static String status(LiveModesController controller) {
    final battery = controller.batteryPercent.value;
    final strapText = battery == null ? strap : '$strap $battery$percent';
    if (controller.state == LiveModesState.strapAway) {
      return '$strapAway$separator$noGpsIndoors';
    }
    return switch (controller.mode) {
      LiveMode.runIntervals => _gpsStatus(strapText, controller),
      LiveMode.indoorCardio => '$strapText$separator$noGpsIndoors',
      LiveMode.strengthRest ||
      LiveMode.strengthSet => _strengthStatus(strapText, controller),
      LiveMode.hiit => _hiitStatus(strapText, controller),
      LiveMode.mindBody =>
        controller.quietStrap ? '$strapText$separator$quietStrap' : strapText,
      LiveMode.games => _gamesStatus(strapText, controller),
    };
  }

  static String _gpsStatus(String strapText, LiveModesController controller) {
    final accuracy = controller.gpsAccuracyM;
    return accuracy == null
        ? '$strapText$separator$gps'
        : '$strapText$separator$gps \u00b1$accuracy m';
  }

  static String _strengthStatus(
    String strapText,
    LiveModesController controller,
  ) {
    final exercise = controller.exercise;
    return exercise == null ? strapText : '$strapText$separator$exercise';
  }

  static String _hiitStatus(String strapText, LiveModesController controller) {
    final preset = switch (controller.setup.value.hiitPreset) {
      HiitPreset.tabata => tabata,
      HiitPreset.fortyTwenty => fortyTwenty,
      HiitPreset.custom || null => customPreset,
    };
    return '$strapText$separator$preset';
  }

  static String _gamesStatus(String strapText, LiveModesController controller) {
    final minutes = controller.periodMinutes;
    if (minutes == null) return strapText;
    final count = controller.periodCount;
    return count == null
        ? '$strapText$separator$minutes $min'
        : '$strapText$separator$count \u00d7 $minutes $min';
  }

  static String clock(int? seconds) =>
      seconds == null ? empty : formatClockDuration(seconds);

  static String metres(int? value) => value == null ? empty : '$value';

  static String kilometres(double? value) =>
      value == null ? empty : value.toStringAsFixed(2);

  static String count(int? value) => value == null ? empty : '$value';

  /// `164 · Z4`, or the bare number when no zone is known.
  static String zoneChip(int? bpm, int? zone) {
    if (bpm == null) return '$empty $bpm';
    return zone == null
        ? '$bpm'
        : '$bpm$separator'
              'Z$zone';
  }

  /// `118 · down 38`, the rest frame's chip.
  static String heartDrop(int? bpm, int? drop) {
    if (bpm == null) return empty;
    return drop == null
        ? '$bpm'
        : '$bpm$separator'
              'down $drop';
  }

  static String bpmDown(int? value, int? drop) {
    if (value == null) return empty;
    return drop == null ? '$value $bpm' : '$value $bpm, down $drop';
  }

  /// `REP 3 · M TO GO`.
  static String repCaption(int rep) => 'REP $rep$separator$toGo';

  /// `Zone 3`, or `Zones 3-4`.
  static String targetZoneShort(int? low, int? high) {
    if (low == null) return targetZone;
    return high == null || high == low
        ? '$zonePrefix$low'
        : '$zonePrefix$low-$high';
  }

  static String zoneTarget(int? low, int? high) {
    if (low == null) return targetZone;
    return high == null || high == low
        ? '$targetZone $low'
        : '$targetZone $low-$high';
  }

  /// `PACE 2:16 /400 M`, the rep pace at the plan distance.
  static String repPace(int? pace, int? metres) {
    if (pace == null || metres == null || metres <= 0) return empty;
    return 'PACE ${formatClockDuration(pace * metres ~/ 1000)} /$metres M';
  }

  /// `THEN 10 S REST` under the work countdown.
  static String thenRestText(int? restSec) =>
      restSec == null ? then : '$then $restSec S $restChip';

  /// `THEN 20 S WORK` under the rest countdown.
  static String thenWork(int? workSec) =>
      workSec == null ? then : '$then $workSec S $workChip';

  /// `12:50 LEFT IN HALF`.
  static String periodLeft(String clock, PeriodSplit? split) =>
      '$clock ${leftInName(split)}';

  static String repsDone(int current, int total) => '$reps $current OF $total';

  static String repPlan(int? reps, int? metres) {
    if (reps == null) return empty;
    return metres == null ? '$reps \u00d7' : '$reps \u00d7 $metres m';
  }

  static String inZoneMinutes(int done, int goal) => '$done $of $goal $min';

  static String setsOf(int current, int total) => '$sets $current $of $total';

  static String setCaption(int current, int total) => 'SET $current OF $total';

  static String nextSet(int current, int total) =>
      '${setCaption(current, total)} $next';

  static String restAfterText(int? restSec) => restSec == null
      ? restAfter
      : '$restAfter ${formatClockDuration(restSec)} $restAfterTail';

  static String startSetText(int set) => '$startSet $set';

  static String setRow(int? reps, int? weightKg) {
    if (reps == null && weightKg == null) return empty;
    final repsText = reps == null ? empty : '$reps';
    final weightText = weightKg == null
        ? empty
        : displayWeight(weightKg.toDouble());
    return '$repsText \u00d7 $weightText';
  }

  static String setDoneTitle(int set) => 'Set $set done';

  static String roundOf(int round, int? total) =>
      total == null ? '$round' : '$round OF $total';

  static String peakBpm(int? value) => value == null ? empty : '$value $bpm';

  static String effortOf(int? value, int total) =>
      value == null ? empty : '$value $of $total';

  static String ofMinutes(int? minutes) =>
      minutes == null ? timeCaption : 'OF $minutes MIN';

  static String timeOfMinutes(int? minutes) =>
      minutes == null ? timeCaption : '$timeOf $minutes MIN';

  /// `1ST HALF`, `2ND QUARTER`, `PERIOD 2`.
  static String periodName(int period, PeriodSplit? split, int? count) {
    final ordinal = switch (period) {
      1 => '1ST',
      2 => '2ND',
      3 => '3RD',
      _ => '${period}TH',
    };
    return switch (split) {
      PeriodSplit.halves => '$ordinal HALF',
      PeriodSplit.quarters => '$ordinal QUARTER',
      PeriodSplit.periods ||
      null => count == null ? 'PERIOD $period' : 'PERIOD $period $of $count',
    };
  }

  /// `LEFT IN HALF` and its friends.
  static String leftInName(PeriodSplit? split) => switch (split) {
    PeriodSplit.halves => '$leftIn HALF',
    PeriodSplit.quarters => '$leftIn QUARTER',
    PeriodSplit.periods || null => '$leftIn PERIOD',
  };

  static String endPeriodLabel(PeriodSplit? split) => switch (split) {
    PeriodSplit.halves => endHalf,
    PeriodSplit.quarters => endQuarter,
    PeriodSplit.periods || null => endPeriod,
  };

  static String stepsCount(int? value) {
    if (value == null) return empty;
    final text = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      if (i > 0 && (text.length - i) % 3 == 0) buffer.write(',');
      buffer.write(text[i]);
    }
    return buffer.toString();
  }
}
