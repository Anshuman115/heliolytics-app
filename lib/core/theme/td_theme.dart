// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

/// The Thirty Dots theme for one appearance mode and one day state.
///
/// The day state only selects the accent pair; the rest of the palette follows
/// the mode. Screens choose the day state from the day they show.
ThemeData tdTheme(TdMode mode, TdDayState state) {
  final colors = TdColors.of(mode, state);
  return ThemeData(
    useMaterial3: true,
    brightness: mode == TdMode.dark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: colors.bg,
    fontFamily: TdFont.fontSans,
    // No Material type geometry: text without its own height uses the font's
    // line metrics, as OpenPencil draws it.
    typography: Typography.material2021(
      englishLike: _withoutHeight(Typography.englishLike2021),
      dense: _withoutHeight(Typography.dense2021),
      tall: _withoutHeight(Typography.tall2021),
    ),
    extensions: <ThemeExtension<dynamic>>[colors],
    datePickerTheme: _datePicker(colors),
    timePickerTheme: _timePicker(colors),
    textTheme: const TextTheme(
      displayLarge: TextStyle(
        fontSize: TdSize.fsHero,
        fontWeight: TdWeight.fwBold,
      ),
      displayMedium: TextStyle(
        fontSize: TdSize.fsDisplay,
        fontWeight: TdWeight.fwBold,
      ),
      displaySmall: TextStyle(
        fontSize: TdSize.fsDisplaySm,
        fontWeight: TdWeight.fwBold,
      ),
      headlineLarge: TextStyle(
        fontSize: TdSize.fsH1,
        fontWeight: TdWeight.fwBold,
      ),
      headlineMedium: TextStyle(
        fontSize: TdSize.fsH2,
        fontWeight: TdWeight.fwBold,
      ),
      headlineSmall: TextStyle(
        fontSize: TdSize.fsH3,
        fontWeight: TdWeight.fwSemibold,
      ),
      titleLarge: TextStyle(
        fontSize: TdSize.fsTitle,
        fontWeight: TdWeight.fwSemibold,
      ),
      titleMedium: TextStyle(
        fontSize: TdSize.fsTitleSm,
        fontWeight: TdWeight.fwSemibold,
      ),
      titleSmall: TextStyle(
        fontSize: TdSize.fsValue,
        fontWeight: TdWeight.fwSemibold,
      ),
      bodyLarge: TextStyle(
        fontSize: TdSize.fsBodyLg,
        fontWeight: TdWeight.fwRegular,
      ),
      bodyMedium: TextStyle(
        fontSize: TdSize.fsBody,
        fontWeight: TdWeight.fwRegular,
      ),
      bodySmall: TextStyle(
        fontSize: TdSize.fsSm,
        fontWeight: TdWeight.fwRegular,
      ),
      labelLarge: TextStyle(
        fontSize: TdSize.fsLabelPlus,
        fontWeight: TdWeight.fwMedium,
      ),
      labelMedium: TextStyle(
        fontSize: TdSize.fsLabel,
        fontWeight: TdWeight.fwMedium,
      ),
      labelSmall: TextStyle(
        fontSize: TdSize.fsCaption,
        fontWeight: TdWeight.fwMedium,
      ),
    ),
  );
}

/// The accent under a picked value, else [rest].
WidgetStateProperty<Color?> _picked(Color? accent, Color? rest) =>
    WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected) ? accent : rest,
    );

DatePickerThemeData _datePicker(TdColors colors) {
  final button = TextButton.styleFrom(foregroundColor: colors.ink);
  final dayText = WidgetStateProperty.resolveWith((states) {
    if (states.contains(WidgetState.selected)) return colors.onac;
    return states.contains(WidgetState.disabled) ? colors.dim : colors.ink;
  });
  return DatePickerThemeData(
    backgroundColor: colors.card,
    surfaceTintColor: Colors.transparent,
    headerForegroundColor: colors.ink,
    weekdayStyle: TextStyle(color: colors.mut),
    subHeaderForegroundColor: colors.ink,
    dayForegroundColor: dayText,
    dayBackgroundColor: _picked(colors.ac, null),
    todayForegroundColor: dayText,
    todayBackgroundColor: _picked(colors.ac, null),
    todayBorder: BorderSide(color: colors.mut),
    yearForegroundColor: dayText,
    yearBackgroundColor: _picked(colors.ac, null),
    dividerColor: colors.line,
    cancelButtonStyle: button,
    confirmButtonStyle: button,
  );
}

TimePickerThemeData _timePicker(TdColors colors) {
  final button = TextButton.styleFrom(foregroundColor: colors.ink);
  return TimePickerThemeData(
    backgroundColor: colors.card,
    // The theme's display sizes do not fit the picker's fixed boxes.
    hourMinuteTextStyle: const TextStyle(
      fontSize: TdSize.fsNum52,
      fontWeight: TdWeight.fwBold,
    ),
    hourMinuteColor: WidgetStateColor.resolveWith(
      (states) =>
          states.contains(WidgetState.selected) ? colors.ac : colors.well,
    ),
    hourMinuteTextColor: WidgetStateColor.resolveWith(
      (states) =>
          states.contains(WidgetState.selected) ? colors.onac : colors.ink,
    ),
    timeSelectorSeparatorColor: WidgetStatePropertyAll(colors.mut),
    dayPeriodColor: WidgetStateColor.resolveWith(
      (states) =>
          states.contains(WidgetState.selected) ? colors.ac : colors.well,
    ),
    dayPeriodTextColor: WidgetStateColor.resolveWith(
      (states) =>
          states.contains(WidgetState.selected) ? colors.onac : colors.ink,
    ),
    dayPeriodBorderSide: BorderSide(color: colors.line),
    dialBackgroundColor: colors.well,
    dialHandColor: colors.ac,
    dialTextColor: WidgetStateColor.resolveWith(
      (states) =>
          states.contains(WidgetState.selected) ? colors.onac : colors.ink,
    ),
    entryModeIconColor: colors.mut,
    helpTextStyle: TextStyle(fontSize: TdSize.fsSm, color: colors.mut),
    cancelButtonStyle: button,
    confirmButtonStyle: button,
  );
}

/// Material's type geometry minus line height and letter spacing: sizes and
/// weights stay (text fields read them), and text without its own height or
/// spacing draws with the font's metrics, as OpenPencil does.
TextTheme _withoutHeight(TextTheme theme) {
  TextStyle? strip(TextStyle? style) => style == null
      ? null
      : TextStyle(
          inherit: style.inherit,
          fontSize: style.fontSize,
          fontWeight: style.fontWeight,
          textBaseline: style.textBaseline,
        );
  return TextTheme(
    displayLarge: strip(theme.displayLarge),
    displayMedium: strip(theme.displayMedium),
    displaySmall: strip(theme.displaySmall),
    headlineLarge: strip(theme.headlineLarge),
    headlineMedium: strip(theme.headlineMedium),
    headlineSmall: strip(theme.headlineSmall),
    titleLarge: strip(theme.titleLarge),
    titleMedium: strip(theme.titleMedium),
    titleSmall: strip(theme.titleSmall),
    bodyLarge: strip(theme.bodyLarge),
    bodyMedium: strip(theme.bodyMedium),
    bodySmall: strip(theme.bodySmall),
    labelLarge: strip(theme.labelLarge),
    labelMedium: strip(theme.labelMedium),
    labelSmall: strip(theme.labelSmall),
  );
}
