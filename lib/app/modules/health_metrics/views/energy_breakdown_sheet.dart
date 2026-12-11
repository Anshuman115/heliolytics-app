// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/energy_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';

/// The where-it-went sheet over the Energy page: what filled the battery and
/// what spent it, part by part.
class EnergyBreakdownSheet extends StatelessWidget {
  const EnergyBreakdownSheet({super.key, required this.controller});

  final EnergyController controller;

  static const double _sheetHeight = 452;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: controller.closeBreakdown,
          child: ColoredBox(
            color: context.td.ink.withValues(alpha: 0.45),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(height: _sheetHeight, child: _sheet(context)),
        ),
      ],
    );
  }

  Widget _sheet(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp12,
        TdSize.sp20,
        TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: td.line,
                borderRadius: BorderRadius.circular(TdSize.rBar),
              ),
            ),
          ),
          Text(
            '${HealthMetricsCopy.energyLabel}${HealthMetricsCopy.dot}'
            '${controller.dayLabel}',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: td.mut,
              letterSpacing: 1,
            ),
          ),
          SizedBox(
            height: 38,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    HealthMetricsCopy.whereItWent,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsNum30,
                      fontWeight: TdWeight.fwBold,
                      color: td.ink,
                      height: 1,
                    ),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: controller.closeBreakdown,
                  child: Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: td.well,
                      borderRadius: BorderRadius.circular(TdSize.rXl),
                    ),
                    child: Icon(TdIcons.x, size: 16, color: td.ink),
                  ),
                ),
              ],
            ),
          ),
          _head(
            context,
            label: HealthMetricsCopy.rechargedHead,
            total: HealthMetricsCopy.signed(controller.recharged ?? 0),
          ),
          _row(
            context,
            icon: TdIcons.moon,
            label: HealthMetricsCopy.sleepPart,
            value: HealthMetricsCopy.signed(controller.sleepRecharge ?? 0),
          ),
          _row(
            context,
            icon: TdIcons.armchair,
            label: HealthMetricsCopy.calmRestPart,
            value: HealthMetricsCopy.signed(controller.calmRestRecharge ?? 0),
          ),
          _head(
            context,
            label: HealthMetricsCopy.drainedHead,
            total: HealthMetricsCopy.signedDown(controller.drained ?? 0),
          ),
          _split(context),
          _parts(context),
          _dominantLabel(context),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.closeBreakdown,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: td.ac,
                borderRadius: BorderRadius.circular(TdSize.rButton),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: TdSize.sp8,
                children: [
                  Icon(TdIcons.check, size: 18, color: td.onac),
                  Text(
                    HealthMetricsCopy.gotIt,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsTitleSm,
                      fontWeight: TdWeight.fwBold,
                      color: td.onac,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _head(
    BuildContext context, {
    required String label,
    required String total,
  }) {
    final td = context.td;
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: td.mut,
              letterSpacing: 1,
            ),
          ),
          Text(
            total,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsTitleSm,
              fontWeight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final td = context.td;
    return SizedBox(
      height: 44,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Icon(icon, size: 20, color: td.acx),
            Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwMedium,
                color: td.ink,
              ),
            ),
            const Spacer(),
            Text(
              value,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _split(BuildContext context) {
    final td = context.td;
    final fractions = controller.drainFractions;
    final colors = [td.dg, td.df, td.dl];
    return SizedBox(
      height: 10,
      child: Row(
        spacing: TdSize.sp3,
        children: [
          for (var index = 0; index < fractions.length; index++)
            if (fractions[index] > 0)
              Expanded(
                flex: (fractions[index] * 1000).round(),
                child: Container(
                  decoration: BoxDecoration(
                    color: colors[index],
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _parts(BuildContext context) {
    final td = context.td;
    final parts = [
      (HealthMetricsCopy.movementPart, td.dg, EnergyDrainPart.movement),
      (HealthMetricsCopy.stressPart, td.df, EnergyDrainPart.stress),
      (HealthMetricsCopy.awakePart, td.dl, EnergyDrainPart.awake),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final (label, color, part) in parts)
          Row(
            spacing: TdSize.sp6,
            children: [
              Row(
                spacing: TdSize.sp5,
                children: [
                  Container(
                    width: TdSize.sp10,
                    height: TdSize.sp10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                    ),
                  ),
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwRegular,
                      color: td.mut,
                    ),
                  ),
                ],
              ),
              Text(
                HealthMetricsCopy.signedDown(controller.drainPart(part) ?? 0),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _dominantLabel(BuildContext context) {
    final td = context.td;
    final dominant = controller.drainDominant;
    if (dominant == null) return const SizedBox.shrink();
    final part = switch (dominant) {
      EnergyDrainPart.movement => HealthMetricsCopy.movementPart,
      EnergyDrainPart.stress => HealthMetricsCopy.stressPart,
      EnergyDrainPart.awake => HealthMetricsCopy.awakePart,
    };
    return Row(
      spacing: TdSize.sp6,
      children: [
        Icon(TdIcons.footprints, size: 16, color: td.acx),
        Text(
          '${HealthMetricsCopy.mostlyPrefix}${part.toLowerCase()}',
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            fontWeight: TdWeight.fwRegular,
            color: td.mut,
          ),
        ),
      ],
    );
  }
}
