import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/data/models/sport.dart';

/// The words the sport chooser puts around its sports.
abstract final class SportChooserCopy {
  static const String clearSearch = 'Clear search';
  static const String startTitle = 'Start a workout';
  static const String changeTitle = 'Change sport';
  static const String strapReady = 'Strap ready';
  static const String searchHint = 'Search all sports';

  static const String usual = 'YOUR USUAL';
  static const String usualNote = 'opens on last settings';
  static const String recent = 'RECENT';
  static const String allSports = 'ALL SPORTS';
  static const String results = 'RESULTS';
  static const String firstWorkout = 'FIRST WORKOUT';
  static const String pickSport = 'Pick a sport';
  static const String usualLandsHere = 'your usual lands here';
  static const String topMatchFirst = 'top match first';
  static const String timeStillCounts = 'Time and heart rate still count';

  static const String justStart = 'Just start';
  static const String startAsWorkout = 'Start as Workout';

  static const String now = 'NOW';
  static const String goalCarries = 'Goal carries over if it fits';
  static const String routeNeedsGps = "Route needs your phone's GPS";
  static const String loadingLabel = 'loading';
  static const String failedTitle = "Your usual didn't load";
  static const String failedSubtitle = 'All sports still work';
  static const String retry = 'Retry';
  static const String offlineTitle = "You're offline";
  static const String offlineSubtitle = 'Usual saved on this phone';

  static const String separator = ' \u00b7 ';

  static const List<String> weekdayShort = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static String start(String sport) => 'Start ${sport.toLowerCase()}';

  static String choose(String sport) => 'Choose ${sport.toLowerCase()}';

  static String switchTo(String sport) => 'Switch to $sport';

  static String noSportCalled(String query) =>
      'No sport called \u201c$query\u201d';

  static String sportsCount(int count) =>
      count == 1 ? '1 sport' : '$count sports';

  static String distanceIn(double metres, String duration) =>
      '${displayDistance(metres)} in $duration';

  static String sets(int count) => '$count sets';

  static String minutes(int count) => '$count min';

  static String familyTitle(SportFamily family) => switch (family) {
    SportFamily.distance => 'Distance',
    SportFamily.indoorCardio => 'Indoor cardio',
    SportFamily.strengthIntervals => 'Strength and intervals',
    SportFamily.mindBody => 'Mind and body',
    SportFamily.games => 'Games',
    SportFamily.other => 'Other',
  };

  static String familySubtitle(SportFamily family) => switch (family) {
    SportFamily.distance => 'Route, distance and pace',
    SportFamily.indoorCardio => 'Time, heart rate and calories',
    SportFamily.strengthIntervals => 'Sets, reps and rounds',
    SportFamily.mindBody => 'Time and heart rate',
    SportFamily.games => 'Time, heart rate and effort',
    SportFamily.other => 'Time and heart rate',
  };
}
