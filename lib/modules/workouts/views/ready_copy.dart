import 'package:intl/intl.dart';

import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/services/workouts/workout_track_math.dart';
import 'package:heliolytics/modules/workouts/controllers/ready_controller.dart';

/// The words the Ready screen puts around its numbers.
abstract final class ReadyCopy {
  static const String back = 'Back';
  static const String separator = ' \u00b7 ';

  static const String time = 'TIME';
  static const String countsUp = 'counts up';
  static const String endsWhenStop = 'Ends when you stop it';

  static const String lastTime = 'LAST TIME';
  static const String notLoaded = 'not loaded';

  static const String outdoor = 'Outdoor';
  static const String outdoorSub = "Route from your phone's GPS";
  static const String indoorSub = 'Distance from your steps';
  static const String locationOffSub = 'Location is off';

  static const String buzzAbove = 'Buzz above';
  static const String heartRate = 'HEART RATE';
  static const String buzzMyStrap = 'Buzz my strap';
  static const String close = 'Close';
  static const String bpm = 'bpm';
  static const String buzzOff = 'Off';
  static const String buzzSaveFailed = 'Not saved. Try again.';
  static const String done = 'Done';

  static String bpmLimit(int bpm) => '$bpm bpm';

  static const String strapNotConnected = 'Strap not connected';
  static const String strapSyncSub = 'Heart rate fills in after sync';
  static const String connect = 'Connect';
  static const String startAnyway = 'Start anyway';
  static const String lastTimeFailed = "Last time didn't load";
  static const String lastTimeFailedSub = 'You can still start';
  static const String retry = 'Retry';
  static const String connecting = 'Connecting\u2026';
  static const String endRunningBody = 'It is saved before the new one starts.';
  static const String goToWorkout = 'Go to workout';
  static const String endIt = 'End it';

  static String endRunningTitle(Sport running) {
    final name = running.name == running.name.toUpperCase()
        ? running.name
        : running.name.toLowerCase();
    return 'End your $name?';
  }
  static const String offline = "You're offline";
  static const String offlineSub = 'Saved on phone, uploads later';
  static const String locationReason =
      'Allow precise location so this workout can draw its route and measure '
      'distance.';
  static const String locationContinue = 'Continue';
  static const String locationNotNow = 'Not now';
  static const String locationOffTitle = 'Location is off';
  static const String locationOffBannerSub = 'No route or GPS distance';
  static const String turnOn = 'Turn on';
  static const String strapBatterySub =
      'Charge it first or it may stop mid-workout.';
  static const String noStrap = 'No strap';

  /// The strap is linked and its first heart rate is still on the way.
  static const String connected = 'Connected';

  static String strapBatteryLow(int percent) => 'Strap battery $percent%';

  /// The hero line: what the user is about to just do.
  static String justDo(Sport sport) => switch (sport.id) {
    'run' || 'trail_run' || 'treadmill' => 'Just run',
    'walk' || 'indoor_walk' || 'dog_walking' => 'Just walk',
    'hike' || 'mountain_hike' => 'Just hike',
    'outdoor_cycling' || 'indoor_cycling' || 'spin_bike' => 'Just ride',
    'open_water_swim' || 'pool_swim' => 'Just swim',
    'rowing_machine' => 'Just row',
    'strength' => 'Just lift',
    'dance' => 'Just dance',
    'climbing' || 'rock_climbing' => 'Just climb',
    'skiing' => 'Just ski',
    'skating' => 'Just skate',
    _ => sport.family == SportFamily.games ? 'Just play' : 'Just move',
  };

  static String? figureValue(
    LastTimeFigure figure,
    ReadyController controller,
  ) => switch (figure) {
    LastTimeFigure.time => _clock(controller.lastDurationSec),
    LastTimeFigure.distance => _km(controller.lastDistanceM),
    LastTimeFigure.pace => _pace(controller.lastPaceSecPerKm),
    LastTimeFigure.averageBpm => controller.lastAverageBpm?.toString(),
    LastTimeFigure.peakBpm => controller.lastPeakBpm?.toString(),
    LastTimeFigure.calories => controller.lastCalories?.toString(),
  };

  static String figureLabel(LastTimeFigure figure) => switch (figure) {
    LastTimeFigure.time => 'Time',
    LastTimeFigure.distance => 'Distance',
    LastTimeFigure.pace => 'Avg pace',
    LastTimeFigure.averageBpm => 'Avg bpm',
    LastTimeFigure.peakBpm => 'Peak bpm',
    LastTimeFigure.calories => 'Active kcal',
  };

  static String dateLabel(DateTime startedAt) =>
      DateFormat('EEE d MMM').format(istWallClock(startedAt));

  static String beatWeekday(DateTime startedAt) {
    final weekday = DateFormat('EEEE').format(istWallClock(startedAt));
    return 'beat ${weekday.toLowerCase()}?';
  }

  static String startLabel(Sport sport, {required bool outdoor}) =>
      switch (sport.id) {
        'run' => outdoor ? 'Start run' : 'Start treadmill run',
        'trail_run' => 'Start trail run',
        'walk' || 'indoor_walk' || 'dog_walking' => 'Start walk',
        'hike' || 'mountain_hike' => 'Start hike',
        'outdoor_cycling' => 'Start outdoor ride',
        'indoor_cycling' || 'spin_bike' => 'Start ride',
        'treadmill' => 'Start treadmill run',
        'rowing_machine' => 'Start rowing',
        'open_water_swim' || 'pool_swim' => 'Start swim',
        'hiit' => 'Start HIIT',
        _ => 'Start ${sport.name.toLowerCase()}',
      };

  static String? _clock(int? seconds) =>
      seconds == null ? null : formatClockDuration(seconds);

  static String? _pace(int? secPerKm) =>
      secPerKm == null ? null : _clock(paceInChosenUnit(secPerKm));

  static String? _km(double? meters) =>
      meters == null ? null : displayDistance(meters);
}
