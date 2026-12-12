// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/appearance/controllers/appearance_controller.dart';
import 'package:heliolytics/app/modules/appearance/views/appearance_copy.dart';

/// The THEME card: the three phone-light choices.
class AppearanceThemeCard extends StatelessWidget {
  const AppearanceThemeCard({super.key, required this.controller});

  final AppearanceController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final selected = controller.themeMode.value;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppearanceCopy.themeCaption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              Text(
                AppearanceCopy.themeWord(selected),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ],
          ),
          SizedBox(
            height: 76,
            child: Row(
              spacing: TdSize.sp8,
              children: [
                for (final mode in ThemeMode.values)
                  Expanded(
                    child: _ThemeTile(
                      icon: switch (mode) {
                        ThemeMode.system => TdIcons.sunMoon,
                        ThemeMode.light => TdIcons.sun,
                        ThemeMode.dark => TdIcons.moon,
                      },
                      label: AppearanceCopy.themeWord(mode),
                      selected: mode == selected,
                      onTap: () => controller.selectTheme(mode),
                    ),
                  ),
              ],
            ),
          ),
          Text(
            AppearanceCopy.themeHelp(selected),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 15 / TdSize.fsSm,
            ),
          ),
        ],
      ),
    );
  }
}

/// One 76 px theme tile: the 22 px icon over the choice's word.
class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: selected ? colors.ink : colors.well,
          borderRadius: BorderRadius.circular(TdSize.rButton),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: TdSize.sp8,
          children: [
            Icon(icon, size: 22, color: selected ? colors.ac : colors.acx),
            Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwBold,
                color: selected ? colors.bg : colors.mut,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
