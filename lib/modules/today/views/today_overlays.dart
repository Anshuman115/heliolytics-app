// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_copy.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';

/// The wash behind a sheet or dialog on Today and Edit Today.
Color todayScrim(BuildContext context) =>
    context.td.onac.withValues(alpha: 0.5);

/// The day picker: the shown month, a Monday-first grid and the entry that
/// closes it. Days after today cannot be picked.
class TodayCalendarSheet extends StatelessWidget {
  const TodayCalendarSheet({super.key, required this.controller});

  final TodayController controller;

  /// OpenPencil's sheet fits five week rows in this height; a month that needs six
  /// rows grows by one.
  static const double _minHeight = 340;

  static const double _rowHeight = 34;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final month = controller.calendarMonth.value;
    final first = DateTime.utc(month.year, month.month);
    final daysInMonth = DateTime.utc(month.year, month.month + 1, 0).day;
    final leading = daysSinceWeekStart(first.weekday, displayWeekStartDay());
    final weeks = ((leading + daysInMonth) / 7).ceil();
    final start = first.subtract(Duration(days: leading));
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _minHeight),
      child: TdCard(
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp18,
          TdSize.sp10,
          TdSize.sp18,
          TdSize.sp16,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp8,
              children: [
                Center(
                  child: Container(
                    width: TdSize.sp40,
                    height: TdSize.sp4,
                    decoration: BoxDecoration(
                      color: td.dl,
                      borderRadius: BorderRadius.circular(TdSize.rBar),
                    ),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: TdSize.sp26),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      TdTap(
                        label: TodayCopy.previousMonth,
                        onTap: controller.showPreviousMonth,
                        child: Icon(
                          TdIcons.chevronLeft,
                          size: TdSize.sp18,
                          color: td.mut,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          TodayCopy.monthYear(month),
                          textAlign: TextAlign.center,
                          style: todaySans(
                            size: TdSize.fsBodyLg,
                            weight: TdWeight.fwBold,
                            color: td.ink,
                          ),
                        ),
                      ),
                      TdTap(
                        label: TodayCopy.nextMonth,
                        control: true,
                        onTap: controller.canShowNextMonth
                            ? controller.showNextMonth
                            : null,
                        child: Icon(
                          TdIcons.chevronRight,
                          size: TdSize.sp18,
                          color: controller.canShowNextMonth ? td.mut : td.dim,
                        ),
                      ),
                    ],
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: TdSize.sp14),
                  child: Row(
                    children: [
                      for (var index = 0; index < 7; index++)
                        Expanded(
                          child: Text(
                            TodayCopy.weekdayInitial(
                              start.add(Duration(days: index)),
                            ),
                            textAlign: TextAlign.center,
                            style: todaySans(
                              size: TdSize.fsTiny,
                              weight: TdWeight.fwSemibold,
                              color: td.mut,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                for (var week = 0; week < weeks; week++)
                  SizedBox(
                    height: _rowHeight,
                    child: Row(
                      children: [
                        for (var column = 0; column < 7; column++)
                          Expanded(
                            child: _DayCell(
                              date: start.add(
                                Duration(days: week * 7 + column),
                              ),
                              month: month.month,
                              controller: controller,
                            ),
                          ),
                      ],
                    ),
                  ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: TdSize.sp28),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          TodayCopy.futureDaysDisabled,
                          style: todaySans(size: TdSize.fsXs, color: td.mut),
                        ),
                      ),
                      TodayInkChip(
                        label: TodayCopy.done,
                        roomy: true,
                        onTap: controller.closeCalendar,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.month,
    required this.controller,
  });

  static const double _size = 30;

  final DateTime date;
  final int month;
  final TodayController controller;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    if (date.month != month) return const SizedBox.shrink();
    final dayKey = dayKeyFor(date);
    final selected = dayKey == controller.selectedDayKey.value;
    final future = controller.isFutureDay(dayKey);
    final number = Text(
      TodayCopy.dayNumber(date),
      style: todaySans(
        size: selected ? TdSize.fsLabel : TdSize.fsSm,
        weight: selected ? TdWeight.fwBold : TdWeight.fwMedium,
        color: selected ? td.onac : (future ? td.dim : td.ink),
      ),
    );
    return TdTap(
      control: true,
      selected: selected,
      onTap: future ? null : () => controller.selectDay(dayKey),
      child: Center(
        child: selected
            ? Container(
                width: _size,
                height: _size,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: td.ac, shape: BoxShape.circle),
                child: number,
              )
            : number,
      ),
    );
  }
}
