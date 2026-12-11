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

  static const String distanceGoal = 'DISTANCE GOAL';
  static const String timeGoal = 'TIME GOAL';
  static const String zoneGoal = 'ZONE GOAL';
  static const String intervalGoal = 'INTERVALS';
  static const String yourZones = 'Your zones';

  static const String km = 'km';
  static const String min = 'min';
  static const String zones = 'zones';
  static const String seconds = 's';
  static const String separator = ' \u00b7 ';
  static const String rangeSeparator = '\u2013';
  static const String plus = '+';
  static const String times = '\u00d7';

  static const String lastTime = 'LAST TIME';
  static const String saved = 'SAVED';
  static const String upToPlans = 'up to 10';

  static const String outdoor = 'Outdoor';
  static const String outdoorSub = "Route from your phone's GPS";
  static const String askToEnd = 'Ask to end when I stop';
  static const String askToEndSub = 'Buzz after 8 min still';

  static const String eachRep = 'Each rep';
  static const String rest = 'Rest';
  static const String save = 'Save';
  static const String noStrap = 'No strap';
  static const String empty = '\u2014';

  static const String timeFigure = 'Time';
  static const String distanceFigure = 'Distance';
  static const String paceFigure = 'Pace';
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

  static String startLabel(Sport sport, DistanceGoal goal) {
    if (goal == DistanceGoal.intervals) return 'Start intervals';
    return switch (sport.id) {
      'run' => 'Start run',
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
      seconds == null ? empty : '${formatClockDuration(seconds)} /km';
}
