// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/app/modules/body/views/body_copy.dart';

/// The vitals heading and the six tiles, coloured by whether each reading is
/// inside the user's own band.
class BodyVitals extends StatelessWidget {
  const BodyVitals({super.key, required this.controller});

  final BodyController controller;

  @override
  Widget build(BuildContext context) {
    final vitals = controller.vitals;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: TdSize.sp4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                BodyCopy.vitals,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: context.td.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              _Headline(controller: controller),
            ],
          ),
        ),
        for (var row = 0; row < 2; row++)
          Row(
            spacing: TdSize.sp8,
            children: [
              for (var column = 0; column < 3; column++)
                Expanded(
                  child: _VitalTile(
                    value: vitals[row * 3 + column],
                    stressZone: controller.stressZone,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline({required this.controller});

  final BodyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final missing = controller.vitalReadingCount < controller.vitalCount;
    final off = controller.offCount;
    final building = controller.pageState == BodyPageState.baseline;
    final (icon, label) = building
        ? (TdIcons.hourglass, BodyCopy.building)
        : missing
        ? (
            TdIcons.circleAlert,
            '${controller.vitalReadingCount}${BodyCopy.of}'
                '${controller.vitalCount}',
          )
        : off > 0
        ? (TdIcons.triangleAlert, '$off${BodyCopy.offSuffix}')
        : (TdIcons.check, BodyCopy.allNormal);
    return Row(
      spacing: TdSize.sp4,
      children: [
        Icon(icon, size: 13, color: colors.acx),
        Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwBold,
            color: colors.acx,
            height: 15 / TdSize.fsSm,
          ),
        ),
      ],
    );
  }
}

class _VitalTile extends StatelessWidget {
  const _VitalTile({required this.value, required this.stressZone});

  final BodyVitalValue value;
  final StressZone? stressZone;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final off =
        value.status == BodyVitalStatus.high ||
        value.status == BodyVitalStatus.low;
    final stress = value.vital == BodyVital.stress;
    final accent = off || (stress && value.hasReading);
    final missing =
        value.status == BodyVitalStatus.missing ||
        value.status == BodyVitalStatus.baseline;
    final background = accent
        ? colors.ac
        : missing
        ? null
        : colors.well;
    final labelColor = accent ? colors.onac : colors.mut;
    final valueColor = accent
        ? colors.onac
        : missing
        ? colors.dim
        : colors.ink;
    final unit = BodyCopy.unit(value.vital);
    final caption = stress
        ? stressZone == null
              ? BodyCopy.status(value.status)
              : BodyCopy.stressCaption(stressZone!)
        : BodyCopy.status(value.status);
    return Container(
      height: 74,
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp10,
        vertical: TdSize.sp8,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(TdSize.rXl),
        border: background == null
            ? Border.all(
                color: colors.df,
                width: TdSize.rHair,
                strokeAlign: BorderSide.strokeAlignInside,
              )
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp2,
        children: [
          Text(
            BodyCopy.label(value.vital),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwRegular,
              color: labelColor,
              height: 13 / TdSize.fsXs,
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp2,
            children: [
              Flexible(
                child: Text(
                  value.value ?? '\u2014',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsValue,
                    fontWeight: TdWeight.fwBold,
                    color: valueColor,
                    height: 1,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
              ),
              if (unit != null && (value.vital == BodyVital.spo2 || accent))
                Text(
                  unit,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsTiny,
                    fontWeight: TdWeight.fwRegular,
                    color: accent ? colors.onac : colors.mut,
                    height: 11 / TdSize.fsTiny,
                  ),
                ),
            ],
          ),
          Text(
            caption,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsTiny,
              fontWeight: TdWeight.fwRegular,
              color: missing ? colors.dim : labelColor,
              height: 11 / TdSize.fsTiny,
            ),
          ),
        ],
      ),
    );
  }
}
