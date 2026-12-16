// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/modules/hrv_detail/controllers/hrv_detail_controller.dart';
import 'package:heliolytics/app/modules/hrv_detail/views/hrv_detail_copy.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The three rows under the night: Resting HR, Recovery and Sleep, each opening
/// its own page for the day on screen.
class HrvRelatedRows extends StatelessWidget {
  const HrvRelatedRows({super.key, required this.controller});

  final HrvDetailController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.pageState;
    final dayKey = controller.selectedDayKey.value;
    final offline = state == HrvDetailPageState.offline;
    // OpenPencil dims the rows on a saved day and on a day that did not load.
    final dim = offline ? 0.7 : (state == HrvDetailPageState.failed ? 0.8 : 1.0);
    final missing = state == HrvDetailPageState.noReading
        ? 0.8
        : (state == HrvDetailPageState.loading ? 1.0 : dim);
    // OpenPencil hollows the dots when the day has nothing to show.
    final band = state == HrvDetailPageState.noReading ||
            state == HrvDetailPageState.failed
        ? null
        : controller.stripBand(dayKey);
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp16,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 26,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                HrvDetailCopy.related,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 13 / TdSize.fsXs,
                ),
              ),
            ),
          ),
          if (state == HrvDetailPageState.loading)
            const _RowsSkeleton()
          else ...[
            _Row(
              name: HrvDetailCopy.restingHr,
              value: controller.restingHr?.toString(),
              unit: HrvDetailCopy.bpm,
              band: band,
              opacity: missing,
              onTap: () => Get.find<ShellNavController>().open(
                NavTab.trends,
                metric: 'rhr',
                dayKey: dayKey,
              ),
            ),
            _Row(
              name: HrvDetailCopy.recovery,
              value: controller.recoveryScore?.toString(),
              band: band,
              opacity: missing,
              divided: true,
              onTap: () => Get.toNamed<void>(Routes.recovery(dayKey)),
            ),
            _Row(
              name: HrvDetailCopy.sleep,
              value: controller.sleepScore?.toString(),
              band: band,
              opacity: missing,
              divided: true,
              onTap: () => Get.toNamed<void>(Routes.night(dayKey)),
            ),
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.name,
    required this.value,
    this.unit,
    this.band,
    required this.opacity,
    required this.onTap,
    this.divided = false,
  });

  final String name;
  final String? value;
  final String? unit;
  final ReadinessBand? band;
  final double opacity;
  final VoidCallback onTap;
  final bool divided;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final shown = value ?? HrvDetailCopy.emDash;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Opacity(
        opacity: opacity,
        child: Container(
          height: 40,
          decoration: divided
              ? BoxDecoration(
                  border: Border(top: BorderSide(color: colors.line)),
                )
              : null,
          child: Row(
            spacing: TdSize.sp10,
            children: [
              TdDot(kind: dotKindForBand(band), size: 10),
              Text(
                name,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.ink,
                  height: 19 / TdSize.fsBodyLg,
                ),
              ),
              const Spacer(),
              Text(
                shown,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTitleSm,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 20 / TdSize.fsTitleSm,
                ),
              ),
              if (unit != null && value != null)
                Text(
                  unit!,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
              Icon(TdIcons.chevronRight, size: 14, color: colors.dim),
            ],
          ),
        ),
      ),
    );
  }
}

class _RowsSkeleton extends StatelessWidget {
  const _RowsSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    const widths = [90.0, 60.0, 70.0];
    return Column(
      children: [
        for (final (index, width) in widths.indexed)
          Container(
            height: 40,
            decoration: index == 0
                ? null
                : BoxDecoration(
                    border: Border(top: BorderSide(color: colors.line)),
                  ),
            child: Row(
              spacing: TdSize.sp10,
              children: [
                _bar(colors.dl, 10, 10, TdSize.rPill),
                _bar(colors.dl, width, 10, TdSize.rPill),
                const Spacer(),
                _bar(colors.dl, 36, 12, TdSize.rSm),
              ],
            ),
          ),
      ],
    );
  }

  static Widget _bar(Color color, double width, double height, double radius) =>
      Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
        ),
      );
}
