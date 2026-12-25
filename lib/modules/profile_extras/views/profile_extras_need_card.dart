// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_stepper.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/profile_extras/views/profile_extras_copy.dart';

/// The sleep need card: the stepper, the 7 h to 9 h track and its labels.
class ProfileExtrasNeedCard extends StatelessWidget {
  const ProfileExtrasNeedCard({
    super.key,
    required this.needMin,
    required this.fraction,
    required this.isDefault,
    required this.loading,
    required this.onDecrease,
    required this.onIncrease,
    required this.onUseDefault,
  });

  /// The sleep need the card shows, in minutes.
  final int needMin;

  /// Where the need sits on the track, from 0 to 1.
  final double fraction;

  /// Whether the need follows the age default.
  final bool isDefault;
  final bool loading;
  /// Null at the end of the range, which draws the button disabled.
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;
  final VoidCallback onUseDefault;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                ProfileExtrasCopy.sleepCaption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              if (!loading)
                Text(
                  isDefault
                      ? ProfileExtrasCopy.needDefault
                      : ProfileExtrasCopy.needYourChoice,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwBold,
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
            ],
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 43),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TdStepper(
                  icon: TdIcons.minus,
                  onTap: onDecrease,
                  size: 40,
                  iconSize: 18,
                  radius: TdSize.rTile,
                ),
                if (loading)
                  Container(
                    width: 120,
                    height: 34,
                    decoration: BoxDecoration(
                      color: colors.well,
                      borderRadius: BorderRadius.circular(TdSize.rTile),
                    ),
                  )
                else
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        formatHoursMinutes(needMin),
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsNum34,
                          fontWeight: TdWeight.fwBold,
                          color: colors.ink,
                          letterSpacing: -1,
                          height: 43 / TdSize.fsNum34,
                        ),
                      ),
                    ),
                  ),
                TdStepper(
                  icon: TdIcons.plus,
                  onTap: onIncrease,
                  size: 40,
                  iconSize: 18,
                  radius: TdSize.rTile,
                ),
              ],
            ),
          ),
          Container(
            height: 8,
            decoration: BoxDecoration(
              color: colors.well,
              borderRadius: BorderRadius.circular(TdSize.rXs),
            ),
            child: loading
                ? null
                : Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: fraction,
                      child: Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: colors.dg,
                          borderRadius: BorderRadius.circular(TdSize.rXs),
                        ),
                      ),
                    ),
                  ),
          ),
          SizedBox(
            height: 14,
            child: Stack(
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: _RangeLabel(ProfileExtrasCopy.needLowLabel),
                ),
                if (!loading)
                  Align(
                    alignment: Alignment.center,
                    child: isDefault
                        ? const _RangeLabel(
                            ProfileExtrasCopy.defaultForAdults,
                            bold: true,
                          )
                        : TdTap(
                            onTap: onUseDefault,
                            child: _RangeLabel(
                              ProfileExtrasCopy.useDefault,
                              bold: true,
                              color: colors.acx,
                            ),
                          ),
                  ),
                const Align(
                  alignment: Alignment.centerRight,
                  child: _RangeLabel(ProfileExtrasCopy.needHighLabel),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RangeLabel extends StatelessWidget {
  const _RangeLabel(this.text, {this.bold = false, this.color});

  final String text;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      text,
      maxLines: 1,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsCaption,
        fontWeight: bold ? TdWeight.fwBold : TdWeight.fwRegular,
        color: color ?? colors.mut,
        height: 14 / TdSize.fsCaption,
      ),
    );
  }
}
