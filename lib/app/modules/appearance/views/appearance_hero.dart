// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/modules/appearance/controllers/appearance_controller.dart';
import 'package:heliolytics/app/modules/appearance/views/appearance_copy.dart';

/// The Appearance hero: the section's chosen word, its chip and a one-line sub.
class AppearanceHero extends StatelessWidget {
  const AppearanceHero({super.key, required this.controller});

  final AppearanceController controller;

  static const double _line = 62;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.only(
        top: TdSize.sp6,
        left: TdSize.sp4,
        right: TdSize.sp4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp5,
        children: [
          SizedBox(
            height: _line,
            child: Row(
              spacing: TdSize.sp10,
              children: [
                Flexible(
                  child: Text(
                    _word,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsNum62,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      letterSpacing: -1.5,
                      height: 1,
                    ),
                  ),
                ),
                TdPill(
                  label: _chip,
                  tone: PillTone.well,
                  size: PillSize.compact,
                ),
              ],
            ),
          ),
          Text(
            _sub,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }

  bool get _numbers => controller.section.value == AppearanceSection.numbers;

  String get _word => _numbers
      ? AppearanceCopy.numberWord(
          dots: controller.numberStyle.value == NumberStyle.dots,
        )
      : AppearanceCopy.themeWord(controller.themeMode.value);

  String get _chip =>
      _numbers ? AppearanceCopy.numbersChip : AppearanceCopy.themeChip;

  String get _sub => _numbers
      ? (controller.numberStyle.value == NumberStyle.dots
            ? AppearanceCopy.dotsSub
            : AppearanceCopy.plainSub)
      : AppearanceCopy.themeSub(controller.themeMode.value);
}
