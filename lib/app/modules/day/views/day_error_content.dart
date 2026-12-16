// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/day/controllers/day_controller.dart';

/// The error state: the retry card and a ghost card below it.
class DayErrorContent extends StatelessWidget {
  const DayErrorContent({super.key, required this.controller});

  final DayController controller;

  // OpenPencil draws the ghost skeleton bars at hand-picked widths; the values are
  // token sums because no single token matches them.
  static const double _ghostShort = TdSize.sp64 + TdSize.sp16;
  static const double _ghostTall = TdSize.sp64 * 3 + TdSize.sp28;
  static const double _ghostHalf = TdSize.sp64 * 2 + TdSize.sp22;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: TdSize.sp10,
      children: [
        Container(
          padding: const EdgeInsets.all(TdSize.sp20),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(TdSize.rCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: TdSize.sp40 + TdSize.sp4,
                  height: TdSize.sp40 + TdSize.sp4,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.ac,
                    borderRadius: BorderRadius.circular(TdSize.rTile),
                  ),
                  child: Icon(
                    TdIcons.cloudOff,
                    size: TdSize.sp22,
                    color: colors.onac,
                  ),
                ),
              ),
              Text(
                "This day didn't load",
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsHand,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  letterSpacing: -0.5,
                ),
              ),
              Text(
                "The API didn't answer. Try again.",
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 1.4,
                ),
              ),
              TdButton(
                label: 'Try again',
                icon: TdIcons.refreshCw,
                onPressed: controller.load,
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: TdSize.sp18,
            vertical: TdSize.sp16,
          ),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(TdSize.rCard),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              _GhostBar(width: _ghostShort, height: TdSize.sp10),
              _GhostBar(width: _ghostTall, height: TdSize.sp32 + TdSize.sp2),
              _GhostBar(width: _ghostHalf, height: TdSize.sp10),
            ],
          ),
        ),
      ],
    );
  }
}

class _GhostBar extends StatelessWidget {
  const _GhostBar({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.td.well,
        borderRadius: BorderRadius.circular(TdSize.rSm),
      ),
    );
  }
}
