import 'package:heliolytics/modules/profile_extras/controllers/profile_extras_controller.dart';

/// The words the Profile extras screen puts around its fields.
abstract final class ProfileExtrasCopy {
  static const String title = 'Profile extras';

  // Hero words and chips.
  static const String pausedWord = 'Paused';
  static const String optionalChip = 'optional';
  static const String vo2MaxChip = 'VO2 max';
  static const String unsavedChip = 'unsaved';
  static const String savedChip = 'saved';

  static const String subOptional = 'Sharper estimates, all optional';
  static const String subPaused = 'VO2 max pauses while pregnant';
  static const String subNotSaved = 'Not saved yet';
  static const String subReading = 'Reading your profile';
  static const String subActivity = 'Usual activity \u00b7 ';

  // Cards.
  static const String activityCaption = 'USUAL ACTIVITY';
  static const String sleepCaption = 'SLEEP NEED';
  static const String notSet = 'Not set';
  static const String betaBlockers = 'Beta-blockers';
  static const String zonesAdjust = 'Zones adjust';
  static const String pregnant = 'Pregnant';
  static const String pausesVo2Max = 'Pauses VO2 max';
  static const String needDefault = 'Default';
  static const String needYourChoice = 'Your choice';
  static const String defaultForAdults = 'Default for adults';
  static const String useDefault = 'Use default';
  static const String needLowLabel = '7 h';
  static const String needHighLabel = '9 h';

  // Save report and load failure.
  static const String save = 'Save';
  static const String saving = 'Saving\u2026';
  static const String savedToast = 'Saved';
  static const String failedTitle = "Couldn't save";
  static const String failedSub = "Cloud didn't answer";
  static const String retry = 'Retry';
  static const String offlineTitle = "You're offline";
  static const String offlineSub = 'Showing saved copy';
  static const String detailsCaption = 'DETAILS';
  static const String notLoaded = 'Not loaded';
  static const String loadFailed = "Details didn't load.";
  static const String tryAgain = 'Try again';

  /// The five activity levels' words, in frame order.
  static String levelWord(String value) => switch (value) {
    'none' => 'None',
    'light' => 'Light',
    'low' => 'Low',
    'mid' => 'Mid',
    _ => 'High',
  };

  /// What each level asks about a usual week.
  static String levelDetail(String value) => switch (value) {
    'none' => 'Little beyond everyday activity',
    'light' => 'Light activity, 10 minutes or more, 5 or more days a week',
    'low' => '20 to 60 minutes of aerobic exercise a week',
    'mid' => '1 to 3 hours of aerobic exercise a week',
    _ => 'More than 3 hours of aerobic exercise a week',
  };

  /// The activity card's right-hand caption: `Mid aerobic`, or `Not set`.
  static String activityValue(String? level) =>
      level == null ? notSet : '${levelWord(level)} aerobic';

  /// The hero's big word: the paused note, the level, or the unset word.
  static String heroWord(ProfileExtrasHero hero, String? level) =>
      switch (hero) {
        ProfileExtrasHero.paused => pausedWord,
        ProfileExtrasHero.notSet => notSet,
        ProfileExtrasHero.level => levelWord(level ?? 'none'),
      };

  /// The chip beside the hero word. Pregnancy explains the paused word, so it
  /// takes the chip over the save report.
  static String? heroChip({
    required ProfileExtrasState state,
    required ProfileExtrasHero hero,
    required bool dirty,
    required bool hasLevel,
  }) {
    if (hero == ProfileExtrasHero.paused) return vo2MaxChip;
    if (state == ProfileExtrasState.saveFailed) return unsavedChip;
    if (state == ProfileExtrasState.saved) return savedChip;
    if (dirty) return unsavedChip;
    if (!hasLevel) return optionalChip;
    return null;
  }

  /// The line under the hero word.
  static String heroSub({
    required ProfileExtrasState state,
    required ProfileExtrasHero hero,
    required String? level,
  }) {
    if (state == ProfileExtrasState.loading) return subReading;
    if (state == ProfileExtrasState.saveFailed) return subNotSaved;
    return switch (hero) {
      ProfileExtrasHero.paused => subPaused,
      ProfileExtrasHero.notSet => subOptional,
      ProfileExtrasHero.level =>
        '$subActivity${levelWord(level ?? 'none').toLowerCase()} aerobic',
    };
  }
}
