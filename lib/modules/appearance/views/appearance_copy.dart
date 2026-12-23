import 'package:flutter/material.dart' show ThemeMode;

/// The words the Appearance screen draws.
abstract final class AppearanceCopy {
  static const String title = 'Appearance';

  static const String notSaved = 'Not saved';
  static const String notSavedSub = 'This phone could not store it';
  static const String retry = 'Retry';

  static const String numbersCaption = 'NUMBERS';
  static const String themeCaption = 'THEME';
  static const String numbersChip = 'numbers';
  static const String themeChip = 'theme';

  static const String plain = 'Plain';
  static const String dots = 'Dots';
  static const String auto = 'Auto';
  static const String light = 'Light';
  static const String dark = 'Dark';

  static String numberWord({required bool dots}) =>
      dots ? AppearanceCopy.dots : plain;

  static String themeWord(ThemeMode mode) => switch (mode) {
    ThemeMode.light => light,
    ThemeMode.dark => dark,
    ThemeMode.system => auto,
  };

  // Hero subs, one per section and choice.
  static const String plainSub = 'Regular digits in big numbers';
  static const String dotsSub = 'Big numbers made of dots';
  static const String autoSub = 'Follows your phone.';
  static const String lightSub = 'Always light, day or night';
  static const String darkSub = 'Always dark, day or night';

  static String themeSub(ThemeMode mode) => switch (mode) {
    ThemeMode.light => lightSub,
    ThemeMode.dark => darkSub,
    ThemeMode.system => autoSub,
  };

  // The foot lines under each card's choices.
  static const String numbersHelp = 'Big numbers only. Small text stays plain.';
  static const String followPhone = 'Follows your phone.';
  static const String alwaysLight = 'Always light.';
  static const String alwaysDark = 'Always dark.';

  static String themeHelp(ThemeMode mode) => switch (mode) {
    ThemeMode.light => alwaysLight,
    ThemeMode.dark => alwaysDark,
    ThemeMode.system => followPhone,
  };

  static const String savedToast = 'Saved';
}
