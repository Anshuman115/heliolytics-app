// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/hrv_detail/controllers/hrv_detail_controller.dart';
import 'package:heliolytics/app/modules/hrv_detail/views/hrv_detail_copy.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';

/// The HRV page's title bar: back, the screen name and the info button.
class HrvDetailHeader extends StatelessWidget {
  const HrvDetailHeader({super.key, required this.controller});

  final HrvDetailController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp2,
        TdSize.sp4,
        TdSize.sp2,
        TdSize.sp2,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: TdSize.sp10,
        children: [
          TdIconButton(icon: TdIcons.chevronLeft, onPressed: Get.back<void>),
          Expanded(
            child: Row(
              spacing: TdSize.sp4,
              children: [
                Text(
                  HrvDetailCopy.title,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsTitle,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 22 / TdSize.fsTitle,
                  ),
                ),
                Icon(TdIcons.chevronsUpDown, size: 14, color: colors.mut),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The seven day strip: a weekday letter, the day number and that day's dot.
class HrvWeekStrip extends StatelessWidget {
  const HrvWeekStrip({super.key, required this.controller});

  final HrvDetailController controller;

  static final DateFormat _letter = DateFormat('EEEEE');

  @override
  Widget build(BuildContext context) {
    final keys = controller.stripDayKeys;
    final selected = controller.selectedDayKey.value;
    // OpenPencil fades the strip while a day loads.
    final loading = controller.pageState == HrvDetailPageState.loading;
    return Opacity(
      opacity: loading ? 0.45 : 1,
      child: SizedBox(
        height: 67,
        child: Row(
          spacing: TdSize.sp4,
          children: [
            for (final key in keys)
              Expanded(
                child: _Day(
                  dayKey: key,
                  selected: key == selected,
                  today: key == controller.stripDayKeys.last,
                  band: controller.stripBand(key),
                  onTap: () => controller.selectDay(key),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.dayKey,
    required this.selected,
    required this.today,
    required this.band,
    required this.onTap,
  });

  final String dayKey;
  final bool selected;
  final bool today;
  final ReadinessBand? band;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final date = dayKeyToDate(dayKey);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        spacing: TdSize.sp4,
        children: [
          Text(
            HrvWeekStrip._letter.format(date),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              height: 13 / TdSize.fsXs,
            ),
          ),
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              // Today is the accent; a past day picked from the strip is ink,
              // and today keeps a ring so it still reads as today.
              color: selected ? (today ? colors.ac : colors.ink) : colors.well,
              shape: BoxShape.circle,
              border: today && !selected
                  ? Border.all(color: colors.acx, width: 1.5)
                  : null,
            ),
            child: Text(
              '${date.day}',
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwBold,
                color: selected
                    ? (today ? colors.onac : colors.bg)
                    : colors.ink,
                height: 18 / TdSize.fsBody,
              ),
            ),
          ),
          TdDot(kind: dotKindForBand(band), size: 8),
        ],
      ),
    );
  }
}

/// The Day, W, M, 6M and Y bar. OpenPencil draws it with Day picked: the page reads
/// one night, so Day is this page and W, M, 6M and Y open the Trends HRV frame for
/// that range, ending on [dayKey].
class HrvPeriodBar extends StatelessWidget {
  const HrvPeriodBar({super.key, required this.dayKey});

  /// The day the Trends range ends on.
  final String dayKey;

  /// The Trends period each tile after Day opens, in tile order.
  static const List<TrendPeriod> _periods = [
    TrendPeriod.week,
    TrendPeriod.month,
    TrendPeriod.sixMonths,
    TrendPeriod.year,
  ];

  Future<void> _open(TrendPeriod period) async {
    await Get.find<ShellNavController>().open(
      NavTab.trends,
      metric: 'hrv',
      dayKey: dayKey,
      period: period,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: TdSize.sp40,
      padding: const EdgeInsets.all(TdSize.sp4),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Row(
        spacing: TdSize.sp4,
        children: [
          for (final (index, label) in HrvDetailCopy.periods.indexed)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: index == 0 ? null : () => _open(_periods[index - 1]),
                child: Container(
                  height: TdSize.sp32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: index == 0 ? colors.ink : null,
                    borderRadius: BorderRadius.circular(TdSize.rMd),
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwBold,
                      color: index == 0 ? colors.card : colors.mut,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
