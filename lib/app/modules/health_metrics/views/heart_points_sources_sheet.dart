// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/heart_points_day.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/heart_points_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';

/// The sources sheet over the Heart points week: the workouts, walking and
/// everyday minutes that earned the week's points.
class HeartPointsSourcesSheet extends StatelessWidget {
  const HeartPointsSourcesSheet({super.key, required this.controller});

  final HeartPointsController controller;

  static const double _sheetHeight = 470;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: controller.closeSources,
          child: ColoredBox(color: context.td.ink.withValues(alpha: 0.45)),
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
              width: TdSize.sp40,
              height: TdSize.sp4,
              decoration: BoxDecoration(
                color: td.line,
                borderRadius: BorderRadius.circular(TdSize.rBar),
              ),
            ),
          ),
          Text(
            '${HealthMetricsCopy.heartPointsLabel}'
            '${HealthMetricsCopy.dot}${HealthMetricsCopy.lastSevenDays}',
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
                    HealthMetricsCopy.sourcesTitle,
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
                  onTap: controller.closeSources,
                  child: Container(
                    width: TdSize.sp32,
                    height: TdSize.sp32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: td.well,
                      borderRadius: BorderRadius.circular(TdSize.rXl),
                    ),
                    child: Icon(TdIcons.x, size: TdSize.sp16, color: td.ink),
                  ),
                ),
              ],
            ),
          ),
          for (var index = 0; index < controller.sources.length; index++)
            _row(context, controller.sources[index], first: index == 0),
          _info(
            context,
            icon: TdIcons.heartPulse,
            label: HealthMetricsCopy.harderMinutesEarnMore,
          ),
          _info(
            context,
            icon: TdIcons.calendarDays,
            label: HealthMetricsCopy.aimEveryWeek(controller.aim),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.closeSources,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: td.ac,
                borderRadius: BorderRadius.circular(TdSize.rButton),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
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

  Widget _row(
    BuildContext context,
    HeartPointsSource source, {
    required bool first,
  }) {
    final td = context.td;
    return Container(
      height: 44,
      decoration: first
          ? null
          : BoxDecoration(
              border: Border(top: BorderSide(color: td.line)),
            ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Icon(_icon(source.kind), size: TdSize.sp20, color: td.ink),
          Text(
            source.label ?? source.kind,
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwMedium,
              color: td.ink,
            ),
          ),
          const Spacer(),
          Text(
            '${source.points}',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBody,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
            ),
          ),
        ],
      ),
    );
  }

  Widget _info(
    BuildContext context, {
    required IconData icon,
    required String label,
  }) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp6,
      children: [
        Icon(icon, size: TdSize.sp16, color: td.mut),
        Text(
          label,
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

  IconData _icon(String kind) => switch (kind) {
    'walking' => TdIcons.route,
    'everyday' => TdIcons.house,
    _ => TdIcons.footprints,
  };
}
