import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_distance_controller.dart';

/// The words the Live · distance screen puts around its numbers.
abstract final class LiveDistanceCopy {
  static const String separator = ' \u00b7 ';
  static const String percent = '%';

  static const String rec = 'REC';
  static const String pausedChip = 'PAUSED';
  static const String autoPausedChip = 'AUTO-PAUSED';
  static const String starting = 'STARTING';

  static const String paceNow = 'PACE NOW';
  static const String paceEstimated = 'PACE \u00b7 ESTIMATED';
  static const String paceFromSteps = 'PACE \u00b7 FROM STEPS';
  static const String pausedFor = 'PAUSED FOR';
  static const String stillFor = 'STILL FOR';
  static const String timeCaption = 'TIME';
  static const String perKm = '/km';
  static const String avgPrefix = 'AVG';
  static const String avgSuffix = '/KM';
  static const String keptOut = 'KEPT OUT OF AVERAGES';
  static const String lastMoved = 'LAST MOVED';
  static const String distanceWaitsForGps = 'DISTANCE WAITS FOR GPS';
  static const String fromSteps = 'FROM STEPS, \u00b110%';
  static const String noMapNoRoute = 'NO MAP, NO ROUTE';

  static const String breathe = 'breathe';
  static const String weakGpsNote = 'weak GPS';
  static const String almostThere = 'almost there';
  static const String phoneCantSeeYou = "phone can't see you";

  static const String kmCaption = 'KM';
  static const String of = 'OF';
  static const String kmUnit = 'km';
  static const String approx = '\u2248';

  static const String gpsWeakTitle = 'GPS signal weak';
  static const String gpsWeakBody = 'Distance from steps for now';
  static const String offlineTitle = 'Offline';
  static const String offlineBody = 'Saved on phone, uploads later';
  static const String notSavedTitle = 'Not saved yet';
  static const String notSavedBody = 'Still recording';
  static const String retry = 'Retry';
  static const String locationOffTitle = 'Location is off';
  static const String locationOffBody = 'Distance from steps';
  static const String turnOn = 'Turn on';

  static const String findingTitle = 'FINDING GPS';
  static const String useSteps = 'Use steps';
  static const String phoneNearOpenSky = 'Phone near open sky';

  static const String route = 'Route';
  static const String routeGap = 'Route gap';
  static const String gpsFromPhone = 'GPS from your phone';
  static const String phoneLostSky = 'Phone lost the sky';
  static const String mapTilesOffline = 'Map tiles offline';
  static const String routeOnly = 'Route only';

  static const String timeLabel = 'Time';
  static const String paceLabel = 'Pace';
  static const String avgHr = 'Avg HR';
  static const String kcal = 'kcal';
  static const String kmLabel = 'Km';
  static const String empty = '\u2014';

  static const String lapLabel = 'Lap';
  static const String pause = 'Pause';
  static const String resume = 'Resume';
  static const String holdToStop = 'Hold to stop';
  static const String holdToEnd = 'Hold to end';
  static const String letGo = 'Let go to keep running';
  static const String holdOneSecond = 'Hold 1 s';
  static const String endingRun = 'Ending run';
  static const String marked = 'marked';

  static const String laps = 'LAPS';
  static const String lap = 'Lap';

  static const String looksLikeYouStopped = 'Looks like you stopped';
  static const String stillSince = 'Still since';
  static const String endAt = 'End at';
  static const String keepGoing = 'Keep going';

  static const String strap = 'Strap';
  static const String gps = 'GPS';
  static const String noLocation = 'no location';
  static const String findingGpsStatus = 'Finding GPS';

  static String chip(LiveDistanceState state) => switch (state) {
    LiveDistanceState.paused => pausedChip,
    LiveDistanceState.autoPaused => autoPausedChip,
    LiveDistanceState.findingGps => starting,
    _ => rec,
  };

  static bool chipIsAccent(LiveDistanceState state) =>
      state != LiveDistanceState.paused &&
      state != LiveDistanceState.autoPaused &&
      state != LiveDistanceState.findingGps;

  /// The strap and fix line under the sport name.
  static String status({
    required LiveDistanceState state,
    required int? batteryPercent,
    required int? accuracyM,
  }) {
    final strapText = batteryPercent == null
        ? strap
        : '$strap $batteryPercent$percent';
    if (state == LiveDistanceState.offline) {
      final strapLower = batteryPercent == null
          ? strap.toLowerCase()
          : '${strap.toLowerCase()} $batteryPercent$percent';
      return '$offlineTitle$separator$strapLower';
    }
    if (state == LiveDistanceState.locationOff) {
      return '$strapText$separator$noLocation';
    }
    if (state == LiveDistanceState.findingGps) {
      return '$strapText$separator$findingGpsStatus';
    }
    final accuracy = accuracyM;
    if (accuracy == null) return strapText;
    return '$strapText$separator$gps \u00b1$accuracy m';
  }

  static String clock(int seconds) => formatClockDuration(seconds);

  static String pace(int? seconds) =>
      seconds == null ? empty : formatClockDuration(seconds);

  static String averagePace(int? seconds) =>
      '$avgPrefix ${pace(seconds)} $avgSuffix';

  static String zoneChip(int bpm, int? zone) => zone == null
      ? '$bpm'
      : '$bpm$separator'
            'Z$zone';

  static String pausedChipText(int? bpm, int? dropBpm) {
    if (bpm == null) return empty;
    return dropBpm == null
        ? '$bpm'
        : '$bpm$separator'
              'down $dropBpm';
  }

  static String kmCaptionText(int done, int goal) =>
      '$kmCaption $done $of $goal';

  static String distanceText(int? metres, {required bool approximate}) {
    if (metres == null) return empty;
    final km = metres / 1000;
    final value = approximate ? km.toStringAsFixed(1) : km.toStringAsFixed(2);
    return approximate ? '$approx $value $kmUnit' : '$value $kmUnit';
  }

  static String lapMarked(int number, int seconds) =>
      '$lap $number $marked$separator${clock(seconds)}';

  static String lapName(int number) => '$lap $number';

  static String stillSinceText(DateTime at) =>
      '$stillSince ${formatChartTime(at)}';

  static String lastMovedText(DateTime at) =>
      '$lastMoved ${formatChartTime(at)}';

  static String endAtButton(DateTime at) => '$endAt ${formatChartTime(at)}';
}
