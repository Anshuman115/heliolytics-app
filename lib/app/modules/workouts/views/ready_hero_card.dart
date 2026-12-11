// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

/// The goal card shared by the Ready goal frames: a caption row and a stack
/// of rows 8 apart.
class ReadyHeroCard extends StatelessWidget {
  const ReadyHeroCard({
    super.key,
    required this.caption,
    required this.children,
    this.trailing,
  });

  final String caption;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp14,
        TdSize.sp20,
        TdSize.sp16,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          SizedBox(
            height: 26,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  caption,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.mut,
                    letterSpacing: TdSize.lsCaps,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

/// The big goal number with its unit sitting on the number's baseline.
class ReadyHeroNumber extends StatelessWidget {
  const ReadyHeroNumber({super.key, required this.number, required this.unit});

  final String number;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 96,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: TdSize.sp8,
        children: [
          Text(
            number,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsHero,
              fontWeight: TdWeight.fwBold,
              color: colors.ink,
              letterSpacing: -4.32,
              height: 1,
              leadingDistribution: TextLeadingDistribution.even,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: TdSize.sp12),
            child: Text(
              unit,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsValue,
                fontWeight: TdWeight.fwBold,
                color: colors.mut,
                height: 24 / TdSize.fsValue,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One icon and line under a goal number.
class ReadyHeroLine extends StatelessWidget {
  const ReadyHeroLine({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 17,
      child: Row(
        spacing: TdSize.sp6,
        children: [
          Icon(icon, size: 14, color: colors.acx),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The 26 px pencil circle in a goal card's top-right corner.
class ReadyHeroEdit extends StatelessWidget {
  const ReadyHeroEdit({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rToggle),
      ),
      child: Icon(TdIcons.pencil, size: 12, color: colors.mut),
    );
  }
}
