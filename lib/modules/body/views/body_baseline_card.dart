// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/modules/body/views/body_copy.dart';

/// The baseline progress card: how many of the settling nights are scored.
class BodyBaselineCard extends StatelessWidget {
  const BodyBaselineCard({super.key, required this.controller});

  final BodyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final total = controller.baselineTotal;
    final scored = controller.baselineNights;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: TdSize.sp8,
            children: [
              Text(
                BodyCopy.baseline,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              Text(
                'Night $scored of $total',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwBold,
                  color: colors.acx,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ],
          ),
          Wrap(
            spacing: TdSize.sp6,
            runSpacing: TdSize.sp6,
            children: [
              for (var i = 0; i < total; i++)
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < scored ? colors.dg : null,
                    border: i < scored
                        ? null
                        : Border.all(
                            color: colors.df,
                            width: TdSize.rHair,
                            strokeAlign: BorderSide.strokeAlignInside,
                          ),
                  ),
                ),
            ],
          ),
          Text(
            BodyCopy.baselineHint,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
        ],
      ),
    );
  }
}
