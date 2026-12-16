import 'package:flutter/material.dart' show ThemeMode;
import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/app/data/services/storage/theme_service.dart';

/// The Appearance states OpenPencil draws, in priority order.
enum AppearancePageState {
  /// The NUMBERS chips are the section on show.
  numbers,

  /// The THEME chips are the section on show.
  theme,

  /// A choice was just stored.
  saved,
}

/// Which chip row the hero describes.
enum AppearanceSection { numbers, theme }

/// You & settings › Appearance: the number style and the theme colour.
///
/// Both choices live on the phone; there is no server read or write. The
/// page state priority is: saved (the transient report of a change), then the
/// section the user last changed. Applying the theme app-wide and the dots to
/// big numbers belong to their own tickets.
class AppearanceController extends GetxController {
  AppearanceController({
    required NumberStyleStorage numberStyle,
    required ThemeService theme,
  }) : _numberStyle = numberStyle,
       _theme = theme;

  final NumberStyleStorage _numberStyle;
  final ThemeService _theme;

  final Rx<AppearanceSection> section = AppearanceSection.numbers.obs;

  /// True after a choice was stored, until the next change.
  final RxBool saved = false.obs;

  Rx<NumberStyle> get numberStyle => _numberStyle.style;

  Rx<ThemeMode> get themeMode => _theme.mode;

  /// The page state OpenPencil names, in a fixed priority order: the save report,
  /// then the section the chips last changed.
  AppearancePageState get pageState {
    if (saved.value) return AppearancePageState.saved;
    return switch (section.value) {
      AppearanceSection.numbers => AppearancePageState.numbers,
      AppearanceSection.theme => AppearancePageState.theme,
    };
  }

  /// Stores the number style and reports the save.
  Future<void> selectStyle(NumberStyle value) async {
    section.value = AppearanceSection.numbers;
    saved.value = false;
    if (_numberStyle.style.value == value) return;
    try {
      await _numberStyle.setStyle(value);
      saved.value = true;
    } catch (error) {
      AppLogger.instance.log(
        'Appearance save failed',
        tag: 'appearance',
        error: error,
      );
    }
  }

  /// Stores the theme choice and reports the save.
  Future<void> selectTheme(ThemeMode value) async {
    section.value = AppearanceSection.theme;
    saved.value = false;
    if (_theme.mode.value == value) return;
    try {
      await _theme.setMode(value);
      saved.value = true;
    } catch (error) {
      AppLogger.instance.log(
        'Appearance save failed',
        tag: 'appearance',
        error: error,
      );
    }
  }

  /// Hides the saved line without changing either choice.
  void clearSaved() => saved.value = false;
}
