import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/workouts/workout_track_math.dart';
import 'package:heliolytics/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_copy.dart';

/// The words the Live · distance screen puts around its numbers.
abstract final class LiveDistanceCopy {
  static const String back = 'Back';
  static const String separator = ' \u00b7 ';
  static const String percent = '%';

  static const String rec = 'REC';
  static const String pausedChip = 'PAUSED';
  static const String autoPausedChip = 'STANDING STILL';
  static const String starting = 'STARTING';

  static const String paceNow = 'PACE NOW';
  static const String paceEstimated = 'PACE \u00b7 ESTIMATED';
  static const String paceFromSteps = 'PACE \u00b7 FROM STEPS';
  static const String pausedFor = 'PAUSED FOR';
  static const String stillFor = 'STILL FOR';
  static const String timeCaption = 'TIME';
  static String get perKm => '/${distanceUnitLabel()}';
  static const String avgPrefix = 'AVG';
  static String get avgSuffix => perKm.toUpperCase();
  static const String keptOut = 'KEPT OUT OF AVERAGES';
  static const String lastMoved = 'LAST MOVED';
  static const String distanceWaitsForGps = 'DISTANCE WAITS FOR GPS';
  static const String fromSteps = 'FROM STEPS, \u00b110%';
  static const String noMapNoRoute = 'NO MAP, NO ROUTE';

  static const String breathe = 'breathe';
  static const String weakGpsNote = 'weak GPS';
  static const String almostThere = 'almost there';
  static const String phoneCantSeeYou = "phone can't see you";

  static const String distanceCaption = 'DISTANCE';
  static const String approx = '\u2248';

  static const String gpsWeakTitle = 'GPS signal weak';
  static const String gpsWeakBody = 'Distance from steps for now';
  static const String offlineTitle = 'Offline';
  static const String offlineBody = 'Saved on phone, uploads later';
  static const String notSavedTitle = 'Not saved yet';
  static const String notSavedBody = 'Still recording';
  static const String retry = 'Retry';
  static const String saving = 'Saving\u2026';
  static const String noHeartRateTitle = 'No heart rate';

  /// The not saved line after a retry failed.
  static String retryFailed(Object error) =>
      error is ApiException && error.statusCode != null
      ? "The server didn't take it"
      : "Can't reach the server";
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
  static String get kmLabel => displayImperial() ? 'Mi' : 'Km';
  static const String empty = '\u2014';

  static const String looksLikeYouStopped = 'Looks like you stopped';
  static const String stillSince = 'Still since';
  static const String endAt = 'End at';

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

  /// The strap and fix line under the sport name. Without [showStrap] only the
  /// fix is named: the heart-rate card says what is wrong with the strap.
  static String status({
    required LiveDistanceState state,
    required int? batteryPercent,
    required int? accuracyM,
    bool showStrap = true,
  }) {
    final strapText = !showStrap
        ? null
        : batteryPercent == null
        ? strap
        : '$strap $batteryPercent$percent';
    final fix = switch (state) {
      LiveDistanceState.offline => null,
      LiveDistanceState.locationOff => noLocation,
      LiveDistanceState.findingGps => findingGpsStatus,
      _ => accuracyM == null ? null : '$gps \u00b1$accuracyM m',
    };
    return [
      if (state == LiveDistanceState.offline) offlineTitle,
      if (state == LiveDistanceState.offline)
        ?strapText?.toLowerCase()
      else
        ?strapText,
      ?fix,
    ].join(separator);
  }

  static String clock(int seconds) => formatClockDuration(seconds);

  /// A pace given per kilometre, shown per chosen unit.
  static String pace(int? secPerKm) => secPerKm == null
      ? empty
      : formatClockDuration(paceInChosenUnit(secPerKm));

  static String averagePace(int? seconds) =>
      '$avgPrefix ${pace(seconds)} $avgSuffix';

  static String zoneChip(int bpm, int? zone) => zone == null
      ? '$bpm'
      : '$bpm$separator'
            'Z$zone';

  static String pausedChipText(int? bpm, int? dropBpm) {
    if (bpm == null) return empty;
    if (dropBpm == null) return '$bpm';
    final change = dropBpm < 0
        ? WorkoutSummaryCopy.dropValue(dropBpm)
        : 'down $dropBpm';
    return '$bpm$separator$change';
  }

  static String distanceText(int? metres, {required bool approximate}) {
    if (metres == null) return empty;
    final distance = distanceInChosenUnit(metres / 1000);
    final value = distance.toStringAsFixed(approximate ? 1 : 2);
    final text = '$value ${distanceUnitLabel()}';
    return approximate ? '$approx $text' : text;
  }

  static String stillSinceText(DateTime at) =>
      '$stillSince ${formatChartTime(at)}';

  static String lastMovedText(DateTime at) =>
      '$lastMoved ${formatChartTime(at)}';

  static String endAtButton(DateTime at) => '$endAt ${formatChartTime(at)}';
}
