// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/app/modules/body/views/body_copy.dart';

/// The resting state's overnight baseline: the 30-night HRV and resting-HR
/// averages.
class BodyOvernightCard extends StatelessWidget {
  const BodyOvernightCard({super.key, required this.controller});

  final BodyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final hrv = controller.overnightHrv;
    final rhr = controller.overnightRhr;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp12,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                BodyCopy.overnightBaseline,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              Text(
                '${controller.overnightNights} nights',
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
          Row(
            spacing: TdSize.sp16,
            children: [
              _BaseValue(
                label: 'HRV',
                value: hrv == null ? '\u2014' : '${hrv.round()} ms',
              ),
              _BaseValue(
                label: 'RHR',
                value: rhr == null ? '\u2014' : '${rhr.round()} bpm',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BaseValue extends StatelessWidget {
  const _BaseValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsXs,
            fontWeight: TdWeight.fwRegular,
            color: colors.mut,
            height: 13 / TdSize.fsXs,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsTitle,
            fontWeight: TdWeight.fwBold,
            color: colors.ink,
            height: 22 / TdSize.fsTitle,
          ),
        ),
      ],
    );
  }
}
