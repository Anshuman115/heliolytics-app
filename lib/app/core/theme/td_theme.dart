// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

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
    extensions: <ThemeExtension<dynamic>>[colors],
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
