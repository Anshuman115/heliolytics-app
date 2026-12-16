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
    // No Material type geometry: text without its own height uses the font's
    // line metrics, as OpenPencil draws it.
    typography: Typography.material2021(
      englishLike: _withoutHeight(Typography.englishLike2021),
      dense: _withoutHeight(Typography.dense2021),
      tall: _withoutHeight(Typography.tall2021),
    ),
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
