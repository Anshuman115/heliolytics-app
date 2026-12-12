// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/modules/appearance/controllers/appearance_controller.dart';
import 'package:heliolytics/app/modules/appearance/views/appearance_copy.dart';

/// The NUMBERS card: the plain and dot previews as two choices.
class AppearanceNumbersCard extends StatelessWidget {
  const AppearanceNumbersCard({super.key, required this.controller});

  final AppearanceController controller;

  static const String _sample = '78';

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final dots = controller.numberStyle.value == NumberStyle.dots;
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
                AppearanceCopy.numbersCaption,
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
                AppearanceCopy.numberWord(dots: dots),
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
            height: 126,
            child: Row(
              spacing: TdSize.sp10,
              children: [
                Expanded(
                  child: _Choice(
                    label: AppearanceCopy.plain,
                    selected: !dots,
                    onTap: () => controller.selectStyle(NumberStyle.plain),
                    preview: Text(
                      _sample,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsNum58,
                        fontWeight: TdWeight.fwBold,
                        color: colors.ink,
                        letterSpacing: -1.5,
                        height: 1,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: _Choice(
                    label: AppearanceCopy.dots,
                    selected: dots,
                    onTap: () => controller.selectStyle(NumberStyle.dots),
                    preview: TdDotDigits(
                      digits: _sample,
                      dotSize: 9,
                      color: colors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Text(
            AppearanceCopy.numbersHelp,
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

/// One number choice: the 64 px preview and the 18 px radio over its label.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.preview,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget preview;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp10,
          TdSize.sp18,
          TdSize.sp10,
          TdSize.sp14,
        ),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rChip),
        ),
        foregroundDecoration: selected
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(TdSize.rChip),
                border: Border.all(color: colors.ink),
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp12,
          children: [
            SizedBox(height: 64, child: Center(child: preview)),
            SizedBox(
              height: 18,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: TdSize.sp6,
                children: [
                  _Radio(selected: selected),
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwMedium,
                      color: colors.ink,
                      height: 18 / TdSize.fsBody,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The 18 px radio: a filled accent-free ink disc with a check, or a ring.
class _Radio extends StatelessWidget {
  const _Radio({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: 18,
      height: 18,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? colors.ink : null,
        border: selected ? null : Border.all(color: colors.dl),
      ),
      child: selected ? Icon(TdIcons.check, size: 11, color: colors.bg) : null,
    );
  }
}
