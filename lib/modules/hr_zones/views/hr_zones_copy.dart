/// The words the Heart zones screen draws.
abstract final class HrZonesCopy {
  static const String close = 'Close';
  static const String title = 'Heart zones';
  static const String maxHrCaption = 'MAX HEART RATE';
  static const String bpm = 'bpm';
  static const String setMax = 'Set max';
  static const String learnAgain = 'Learn it again';
  static const String learning = 'Learning\u2026';

  static const String zonesCaption = 'ZONES';
  static const String tapToMoveEdges = 'Tap to move edges';
  static const String custom = 'Custom';
  static const String zoneNote = 'Same for every sport. Load uses them.';

  static const String backToUsualZones = 'Back to usual zones';
  static const String resetTitle = 'Back to usual zones?';
  static const String resetBody = 'Edges follow your max again.';
  static const String reset = 'Reset';
  static const String keepMine = 'Keep mine';

  static const String savedToast = 'Zones saved';

  static const String moveItsEdges = 'Move its edges';
  static const String startsAt = 'Starts at';
  static const String endsAt = 'Ends at';
  static const String cancel = 'Cancel';
  static const String save = 'Save';
  static const String saving = 'Saving\u2026';
  static const String saveAgain = 'Save again';

  static const String maxSheetTitle = 'Your max heart rate';
  static const String maxSheetSubtitle =
      'From a test or a flat-out race.';

  static const String saveFailedTitle = "Couldn't save";
  static const String saveFailedSub = "Cloud didn't answer";
  static const String retry = 'Retry';

  static const String loadFailedTitle = "Zones didn't load";
  static const String loadFailedMessage =
      "The API didn't answer. Try again.";
  static const String tryAgain = 'Try again';
  static const String nothingToShow = 'nothing to show yet';

  /// The zone names, in order from zone 1 to zone 5.
  static const List<String> zoneNames = [
    'Easy',
    'Aerobic',
    'Tempo',
    'Threshold',
    'Max',
  ];

  static String zoneName(int zone) => zoneNames[zone - 1];

  /// `ZONE 3`.
  static String zoneCaption(int zone) => 'ZONE $zone';

  /// `ZONE 3 · TEMPO`.
  static String zoneSheetCaption(int zone) =>
      '${zoneCaption(zone)} \u00b7 ${zoneName(zone).toUpperCase()}';

  /// The line under Starts at: what the zone below ends at.
  static String zoneBelowEndsAt(int zone, int startBpm) =>
      'Zone ${zone - 1} ends at ${startBpm - 1}';

  /// The line under Ends at: where the zone above starts.
  static String zoneAboveStartsAt(int zone, int endBpm) =>
      'Zone ${zone + 1} starts at ${endBpm + 1}';
}
