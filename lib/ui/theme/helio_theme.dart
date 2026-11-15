import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_radii.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';

ThemeData buildHelioTheme() {
  const scheme = ColorScheme.dark(
    primary: HelioColors.sleepBlue,
    secondary: HelioColors.strainBlue,
    surface: HelioColors.surface,
    onSurface: HelioColors.textPrimary,
    onSurfaceVariant: HelioColors.textSecondary,
    error: HelioColors.error,
  );
  return ThemeData(
    colorScheme: scheme,
    // Transparent so the global HelioBackdrop gradient (see main.dart) shows
    // through every scaffold instead of a flat fill.
    scaffoldBackgroundColor: Colors.transparent,
    useMaterial3: true,
    textTheme: TextTheme(
      headlineSmall: HelioTypography.scoreMedium,
      titleMedium: HelioTypography.body.copyWith(fontWeight: FontWeight.w600),
      titleSmall: HelioTypography.bodyMuted,
      bodyMedium: HelioTypography.body,
      bodySmall: HelioTypography.bodyMuted,
      labelSmall: HelioTypography.capsLabel,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: HelioColors.canvas,
      elevation: 0,
      centerTitle: true,
      foregroundColor: HelioColors.textPrimary,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: HelioColors.surfaceElevated,
      labelStyle: HelioTypography.capsLabel,
      hintStyle: HelioTypography.bodyMuted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(HelioRadii.card),
        borderSide: const BorderSide(color: HelioColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(HelioRadii.card),
        borderSide: const BorderSide(color: HelioColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(HelioRadii.card),
        borderSide: const BorderSide(color: HelioColors.sleepBlue),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(HelioRadii.card),
        borderSide: const BorderSide(color: HelioColors.error),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: HelioColors.sleepBlue,
        foregroundColor: HelioColors.textPrimary,
        minimumSize: const Size(double.infinity, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HelioRadii.card),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: HelioColors.textPrimary,
        side: const BorderSide(color: HelioColors.border),
        minimumSize: const Size(double.infinity, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HelioRadii.card),
        ),
      ),
    ),
    splashColor: HelioColors.textPrimary.withValues(alpha: 0.06),
    highlightColor: HelioColors.textPrimary.withValues(alpha: 0.04),
  );
}
