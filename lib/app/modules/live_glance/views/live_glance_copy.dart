import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/data/models/sport.dart';

/// Every string the live workout capsule draws.
abstract final class LiveGlanceCopy {
  /// The dot between two parts of a line.
  static const String separator = ' \u00b7 ';

  static const String kmUnit = 'km';

  static const String toGo = 'to go';

  static const String pausedFor = 'Paused for';

  static const String stillGoing = 'Still going?';

  static const String stillSince = 'Still since';

  static const String pause = 'Pause';

  static const String resume = 'Resume';

  static const String end = 'End';

  static const String keepGoing = 'Keep going';

  /// The first line when the finished workout did not reach the server.
  static const String notSaved = 'Not saved yet';

  /// The second line there.
  static const String notSavedCheck = 'Check your connection';

  static const String retry = 'Retry';

  /// The sport name the capsule starts its first line with, the run fallback
  /// for an id the catalog does not know.
  static String sportName(String? sportId) =>
      (sportById(sportId ?? '') ?? sportById('run')!).name;

  /// The first line while recording and paused: `Run · 24:36`.
  static String running(String sportId, int elapsedSec) =>
      '${sportName(sportId)}$separator${formatClockDuration(elapsedSec)}';

  /// The second line while recording: `5:42 /km · 152 bpm · 3.7 km to go`.
  ///
  /// A part the workout has no value for is dropped, so a modes session shows
  /// only its heart rate.
  static String signals({
    required int? paceSecPerKm,
    required int? bpm,
    required int? kmToGoM,
  }) {
    final parts = <String>[
      if (paceSecPerKm != null) '${formatClockDuration(paceSecPerKm)} /km',
      if (bpm != null) '$bpm bpm',
      if (kmToGoM != null)
        '${(kmToGoM / 1000).toStringAsFixed(1)} $kmUnit $toGo',
    ];
    return parts.join(separator);
  }

  /// The first line while paused: `Paused for 1:24`.
  static String paused(int pausedSec) =>
      '$pausedFor ${formatClockDuration(pausedSec)}';

  /// The second line while the phone asks whether the workout is still going.
  static String stillSinceAt(DateTime? stillSince) => stillSince == null
      ? LiveGlanceCopy.stillSince
      : '${LiveGlanceCopy.stillSince} ${formatChartTime(stillSince)}';
}
