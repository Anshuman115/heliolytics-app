// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/display_format.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';

/// The wash the calendar sheet and the Bluetooth dialog sit on.
class TodayScrim extends StatelessWidget {
  const TodayScrim({super.key});

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: context.td.onac.withValues(alpha: 0.5));
}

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
            SizedBox(
              height: TdSize.sp26,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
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
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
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
            SizedBox(
              height: TdSize.sp14,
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
                          date: start.add(Duration(days: week * 7 + column)),
                          month: month.month,
                          controller: controller,
                        ),
                      ),
                  ],
                ),
              ),
            SizedBox(
              height: TdSize.sp28,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    TodayCopy.futureDaysDisabled,
                    style: todaySans(size: TdSize.fsXs, color: td.mut),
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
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

/// The dialog that offers to turn Bluetooth on before a sync.
class TodayBluetoothDialog extends StatelessWidget {
  const TodayBluetoothDialog({super.key, required this.controller});

  final TodayController controller;

  /// OpenPencil draws the dialog 300 wide and its buttons 44 high.
  static const double _width = 300;
  static const double _buttonHeight = 44;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      width: _width,
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp20,
        TdSize.sp20,
        TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.r24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: _buttonHeight,
              height: _buttonHeight,
              decoration: BoxDecoration(
                color: td.ac,
                borderRadius: BorderRadius.circular(TdSize.r15),
              ),
              child: Icon(
                TdIcons.bluetoothOff,
                size: TdSize.sp22,
                color: td.onac,
              ),
            ),
          ),
          Text(
            TodayCopy.bluetoothOff,
            style: todaySans(
              size: TdSize.fsValue,
              weight: TdWeight.fwBold,
              color: td.ink,
              letterSpacing: -0.4,
            ),
          ),
          Text(
            TodayCopy.turnOnBluetooth,
            style: todaySans(size: TdSize.fsSm, color: td.mut),
          ),
          SizedBox(
            height: _buttonHeight,
            child: Row(
              spacing: TdSize.sp8,
              children: [
                Expanded(
                  child: TdButton(
                    label: TodayCopy.later,
                    kind: ButtonKind.secondary,
                    height: _buttonHeight,
                    radius: TdSize.rXl,
                    onPressed: controller.dismissBluetoothPrompt,
                  ),
                ),
                Expanded(
                  child: TdButton(
                    label: TodayCopy.turnOn,
                    icon: TdIcons.bluetooth,
                    height: _buttonHeight,
                    radius: TdSize.rXl,
                    onPressed: controller.turnBluetoothOn,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
