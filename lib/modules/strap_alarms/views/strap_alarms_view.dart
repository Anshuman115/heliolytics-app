// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/strap_alarm.dart';
import 'package:heliolytics/modules/strap/views/strap_header.dart';
import 'package:heliolytics/modules/strap_alarms/controllers/strap_alarms_controller.dart';
import 'package:heliolytics/modules/strap_alarms/views/strap_alarms_copy.dart';

/// Strap › Alarms: the next alarm, the slots on the strap, and the add,
/// edit and delete all flows over it.
class StrapAlarmsView extends GetView<StrapAlarmsController> {
  const StrapAlarmsView({super.key});

  static const Set<StrapAlarmsPageState> _offTone = {
    StrapAlarmsPageState.deleteAllConfirm,
    StrapAlarmsPageState.readFailed,
    StrapAlarmsPageState.strapOffline,
    StrapAlarmsPageState.saveFailed,
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final sheet = controller.alarmSheetOpen.value;
      // The sheets sit outside TdScreen's Scaffold: the Material gives their text the theme's style instead of the debug underline.
      return Material(
        type: MaterialType.transparency,
        child: DayTone(
          state: _offTone.contains(state) ? TdDayState.off : TdDayState.on,
          child: Stack(
            fit: StackFit.expand,
            children: [
              TdScreen(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: TdSize.sp12,
                  children: [
                    const StrapHeader(title: StrapAlarmsCopy.title),
                    if (state == StrapAlarmsPageState.readFailed)
                      TdBanner(
                        icon: TdIcons.refreshCw,
                        title: StrapAlarmsCopy.couldNotRead,
                        subtitle:
                            controller.readError ??
                            StrapAlarmsCopy.didNotAnswer,
                        actionLabel: StrapAlarmsCopy.tryAgain,
                        onAction: controller.load,
                      ),
                    if (state == StrapAlarmsPageState.saveFailed && !sheet)
                      TdBanner(
                        icon: TdIcons.triangleAlert,
                        title: StrapAlarmsCopy.notSaved,
                        subtitle:
                            controller.saveError ??
                            StrapAlarmsCopy.strapDidNotAnswer,
                        actionLabel: StrapAlarmsCopy.retry,
                        onAction: () => unawaited(controller.retrySave()),
                      ),
                    if (state == StrapAlarmsPageState.strapOffline ||
                        state == StrapAlarmsPageState.saveFailed &&
                            !sheet &&
                            !controller.strapConnected)
                      TdBanner(
                        icon: TdIcons.bluetoothOff,
                        title: StrapAlarmsCopy.disconnectedTitle,
                        subtitle: StrapAlarmsCopy.showingLine(
                          controller.readAgo,
                        ),
                        actionLabel: controller.connecting.value
                            ? StrapAlarmsCopy.connecting
                            : StrapAlarmsCopy.connect,
                        onAction: () => unawaited(controller.connect()),
                      ),
                    _Hero(controller: controller, state: controller.listState),
                    _Card(controller: controller, state: state),
                    const Spacer(),
                    if (state == StrapAlarmsPageState.reading) ...[
                      const _LoadingDots(),
                      const SizedBox(height: TdSize.sp12),
                      const _FinePrint(StrapAlarmsCopy.readingStrap),
                      _actions(state),
                    ] else if (_note(controller.listState) != null) ...[
                      Center(
                        child: TdHandNote(
                          _note(controller.listState)!,
                          size: TdHandNoteSize.h2,
                        ),
                      ),
                      _actions(state),
                      _FinePrint(_finePrint(state)),
                    ] else ...[
                      _actions(state),
                      const _FinePrint(StrapAlarmsCopy.tapToStop),
                    ],
                  ],
                ),
              ),
              if (sheet)
                _EditSheet(
                  key: ValueKey<String>(
                    'sheet-${controller.editingIndex.value ?? 'new'}',
                  ),
                  controller: controller,
                  state: state,
                ),
              if (state == StrapAlarmsPageState.deleteAllConfirm)
                _DeleteAllDialog(controller: controller),
              if (state == StrapAlarmsPageState.saved)
                Positioned(
                  left: TdSize.sp16 + TdSize.sp20,
                  right: TdSize.sp16 + TdSize.sp20,
                  bottom: 98,
                  child: TdTap(
                    onTap: controller.dismissSaved,
                    child: const SizedBox(
                      height: 46,
                      child: TdToast(
                        icon: TdIcons.check,
                        label: StrapAlarmsCopy.savedToast,
                        size: TdToastSize.card,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  String? _note(StrapAlarmsPageState state) => switch (state) {
    StrapAlarmsPageState.list ||
    StrapAlarmsPageState.saved ||
    StrapAlarmsPageState.addOrEdit ||
    StrapAlarmsPageState.saving ||
    StrapAlarmsPageState.saveFailed ||
    StrapAlarmsPageState.deleteAllConfirm => StrapAlarmsCopy.quietWakeUp,
    StrapAlarmsPageState.allOff => StrapAlarmsCopy.sleepingIn,
    StrapAlarmsPageState.empty => StrapAlarmsCopy.nothingSet,
    StrapAlarmsPageState.readFailed => StrapAlarmsCopy.noAnswer,
    StrapAlarmsPageState.strapOffline => StrapAlarmsCopy.outOfRange,
    StrapAlarmsPageState.reading => null,
  };

  String _finePrint(StrapAlarmsPageState state) => switch (state) {
    StrapAlarmsPageState.readFailed => StrapAlarmsCopy.alarmsStay,
    StrapAlarmsPageState.strapOffline => StrapAlarmsCopy.connectToChange,
    _ => StrapAlarmsCopy.tapToStop,
  };

  Widget _actions(StrapAlarmsPageState state) {
    final offline = state == StrapAlarmsPageState.strapOffline;
    final reading = state == StrapAlarmsPageState.reading;
    final empty = state == StrapAlarmsPageState.empty;
    final failed = state == StrapAlarmsPageState.readFailed;
    final saving = state == StrapAlarmsPageState.saving;
    if (failed) {
      return TdButton(
        label: StrapAlarmsCopy.tryAgain,
        icon: TdIcons.refreshCw,
        onPressed: controller.load,
      );
    }
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: Opacity(
            opacity: offline ? 0.45 : 1,
            child: TdButton(
              label: StrapAlarmsCopy.addAlarm,
              icon: TdIcons.plus,
              disabled: offline || reading || saving,
              onPressed: offline || reading || saving
                  ? null
                  : () => controller.openAlarm(),
            ),
          ),
        ),
        Expanded(
          child: Opacity(
            opacity: offline || reading || empty ? 0.45 : 1,
            child: TdButton(
              label: StrapAlarmsCopy.deleteAll,
              icon: TdIcons.trash2,
              kind: ButtonKind.secondary,
              onPressed: offline || reading || empty || saving
                  ? null
                  : controller.askDeleteAll,
            ),
          ),
        ),
      ],
    );
  }
}

/// The 10 px line under the actions.
class _FinePrint extends StatelessWidget {
  const _FinePrint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsXs,
        fontWeight: TdWeight.fwRegular,
        color: colors.mut,
        height: 13 / TdSize.fsXs,
      ),
    );
  }
}

/// The hero: the next alarm, or the off, none and missing forms OpenPencil draws.
class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final StrapAlarmsController controller;
  final StrapAlarmsPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final reading = state == StrapAlarmsPageState.reading;
    final failed = state == StrapAlarmsPageState.readFailed;
    final allOff = state == StrapAlarmsPageState.allOff;
    final empty = state == StrapAlarmsPageState.empty;
    final offline = state == StrapAlarmsPageState.strapOffline;
    final muted = failed || allOff || empty || offline;
    final (String hero, String chip) = switch (state) {
      StrapAlarmsPageState.allOff => (
        StrapAlarmsCopy.offHero,
        StrapAlarmsCopy.silent(controller.alarms.length),
      ),
      StrapAlarmsPageState.empty => (
        StrapAlarmsCopy.noneHero,
        StrapAlarmsCopy.noAlarmsChip,
      ),
      StrapAlarmsPageState.readFailed => (
        StrapAlarmsCopy.notRead,
        StrapAlarmsCopy.notReadChip,
      ),
      StrapAlarmsPageState.strapOffline => (
        _heroTime(),
        StrapAlarmsCopy.lastRead,
      ),
      _ => (_heroTime(), StrapAlarmsCopy.nextChip(controller.alarms, _now())),
    };
    final chipDays = _chipDays();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        if (reading) ...[
          const Align(
            alignment: Alignment.centerLeft,
            child: TdSkeleton(
              width: 210,
              height: 56,
              radius: TdSize.rTile,
              tone: SkeletonTone.dl,
            ),
          ),
          const Align(
            alignment: Alignment.centerLeft,
            child: TdSkeleton(
              width: 150,
              height: 14,
              radius: TdSize.rPill,
              tone: SkeletonTone.dl,
            ),
          ),
        ] else if (failed) ...[
          const Align(
            alignment: Alignment.centerLeft,
            child: _Missing(width: 210, height: 56, radius: TdSize.r8),
          ),
          TdPill(
            label: chip,
            icon: TdIcons.bell,
            tone: PillTone.well,
            labelColor: colors.mut,
          ),
        ] else ...[
          SizedBox(
            height: 64,
            child: Text(
              hero,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsDisplaySm,
                fontWeight: TdWeight.fwBold,
                color: muted ? colors.dim : colors.ink,
                height: 64 / TdSize.fsDisplaySm,
              ),
            ),
          ),
          SizedBox(
            height: 29,
            child: Row(
              spacing: TdSize.sp10,
              children: [
                TdPill(
                  label: chip,
                  icon: _chipIcon(allOff),
                  tone: allOff || empty || offline
                      ? PillTone.well
                      : PillTone.accent,
                  labelColor: allOff || empty || offline ? colors.mut : null,
                ),
                Expanded(
                  child: Text(
                    _sub(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsLabel,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                      height: 17 / TdSize.fsLabel,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (!reading && !failed && chipDays.isEmpty) const SizedBox.shrink(),
      ],
    );
  }

  IconData _chipIcon(bool allOff) => allOff
      ? TdIcons.bellOff
      : (chipIconOffline ? TdIcons.bell : TdIcons.bellRing);

  bool get chipIconOffline => state == StrapAlarmsPageState.strapOffline;

  String _heroTime() {
    final next = StrapAlarmsCopy.nextAlarm(controller.alarms, _now());
    if (next != null) return next.$1.time;
    final enabled = controller.alarms.where((slot) => slot.enabled);
    if (enabled.isNotEmpty) return enabled.first.time;
    final rows = controller.alarms;
    return rows.isEmpty ? StrapAlarmsCopy.noneHero : rows.first.time;
  }

  String _sub() => switch (state) {
    StrapAlarmsPageState.allOff => StrapAlarmsCopy.nothingWillBuzz,
    StrapAlarmsPageState.empty => StrapAlarmsCopy.addOneSoftly,
    _ => _chipDays(),
  };

  String _chipDays() {
    if (state == StrapAlarmsPageState.allOff ||
        state == StrapAlarmsPageState.empty ||
        state == StrapAlarmsPageState.readFailed ||
        state == StrapAlarmsPageState.reading) {
      return '';
    }
    final next = StrapAlarmsCopy.nextAlarm(controller.alarms, _now());
    if (next == null) return '';
    return StrapAlarmsCopy.daysLabel(next.$1.daysMask);
  }

  DateTime _now() => controller.now;
}

/// The card the slots sit in: read age, rows, skeletons or missing rows.
class _Card extends StatelessWidget {
  const _Card({required this.controller, required this.state});

  final StrapAlarmsController controller;
  final StrapAlarmsPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final reading = state == StrapAlarmsPageState.reading;
    final failed = state == StrapAlarmsPageState.readFailed;
    final empty = state == StrapAlarmsPageState.empty;
    final offline = state == StrapAlarmsPageState.strapOffline;
    // A write is running, or the strap is not there to take one.
    final locked =
        state == StrapAlarmsPageState.saving || !controller.strapConnected;
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp20,
        TdSize.sp18,
        TdSize.sp20,
        TdSize.sp18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Row(
            children: [
              Text(
                StrapAlarmsCopy.onTheStrap,
                style: _sans(
                  size: TdSize.fsCaption,
                  weight: TdWeight.fwMedium,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              const Spacer(),
              Text(
                _headRight(),
                style: _sans(
                  size: TdSize.fsCaption,
                  weight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ],
          ),
          if (reading)
            for (var index = 0; index < 3; index++) const _SkeletonRow()
          else if (failed)
            for (var index = 0; index < 3; index++) const _MissingRow()
          else if (empty) ...[
            SizedBox(
              height: 38,
              child: Padding(
                padding: const EdgeInsets.only(top: TdSize.sp14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: TdSize.sp8,
                  children: [
                    for (var index = 0; index < 7; index++)
                      const TdDot(kind: DotKind.empty, size: 20),
                  ],
                ),
              ),
            ),
            Text(
              StrapAlarmsCopy.noAlarmsOnStrap,
              style: _sans(
                size: TdSize.fsBody,
                weight: TdWeight.fwRegular,
                color: colors.mut,
                height: 18 / TdSize.fsBody,
              ),
            ),
          ] else
            for (final slot in controller.alarms)
              _AlarmRow(
                slot: slot,
                fresh:
                    state == StrapAlarmsPageState.saved &&
                    slot.index == controller.lastSavedIndex.value,
                dimmed: offline,
                enabled: !locked,
                onToggle: locked
                    ? null
                    : () => unawaited(controller.toggleAlarm(slot)),
                onTap: locked
                    ? null
                    : () => controller.openAlarm(index: slot.index),
              ),
        ],
      ),
    );
  }

  String _headRight() => switch (state) {
    StrapAlarmsPageState.saving => StrapAlarmsCopy.saving,
    StrapAlarmsPageState.reading => StrapAlarmsCopy.reading,
    StrapAlarmsPageState.readFailed => StrapAlarmsCopy.notRead,
    StrapAlarmsPageState.saved =>
      controller.readAgo == 'just now'
          ? StrapAlarmsCopy.readJustNow
          : StrapAlarmsCopy.readAge(controller.readAgo),
    _ => StrapAlarmsCopy.readAge(controller.readAgo),
  };
}

/// One alarm row: time, day dots with their label, and the switch.
class _AlarmRow extends StatelessWidget {
  const _AlarmRow({
    required this.slot,
    required this.fresh,
    required this.dimmed,
    required this.enabled,
    required this.onToggle,
    required this.onTap,
  });

  final StrapAlarm slot;
  final bool fresh;
  final bool dimmed;
  final bool enabled;
  final VoidCallback? onToggle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final off = !slot.enabled;
    return Opacity(
      opacity: dimmed ? 0.45 : 1,
      child: TdTap(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
          child: Row(
            spacing: TdSize.sp12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: TdSize.sp5,
                  children: [
                    Row(
                      spacing: TdSize.sp8,
                      children: [
                        Text(
                          slot.time,
                          style: _sans(
                            size: TdSize.fsNum28,
                            weight: TdWeight.fwBold,
                            color: off ? colors.dim : colors.ink,
                            height: 28 / TdSize.fsNum28,
                          ),
                        ),
                        if (fresh)
                          const TdPill(
                            label: StrapAlarmsCopy.newBadge,
                            tone: PillTone.accent,
                          ),
                      ],
                    ),
                    Row(
                      spacing: TdSize.sp8,
                      children: [
                        Row(
                          spacing: TdSize.sp4,
                          children: [
                            for (final day in StrapAlarmsCopy.daysOf(
                              slot.daysMask,
                            ))
                              TdDot(
                                kind: day ? DotKind.good : DotKind.low,
                                size: 8,
                              ),
                          ],
                        ),
                        Text(
                          StrapAlarmsCopy.daysLabel(slot.daysMask),
                          style: _sans(
                            size: TdSize.fsCaption,
                            weight: TdWeight.fwRegular,
                            color: colors.mut,
                            height: 14 / TdSize.fsCaption,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              TdToggle(
                label: slot.time,
                value: slot.enabled,
                onChanged: enabled && onToggle != null
                    ? (_) => onToggle!()
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The reading card's placeholder rows.
class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: TdSize.sp12),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp8,
              children: [
                TdSkeleton(
                  width: 110,
                  height: 24,
                  radius: TdSize.rLg,
                  tone: SkeletonTone.dl,
                ),
                TdSkeleton(
                  width: 150,
                  height: 10,
                  radius: TdSize.rPill,
                  tone: SkeletonTone.dl,
                ),
              ],
            ),
          ),
          TdSkeleton(
            width: 42,
            height: 26,
            radius: TdSize.rToggle,
            tone: SkeletonTone.dl,
          ),
        ],
      ),
    );
  }
}

/// The read-failed card's outlined missing rows.
class _MissingRow extends StatelessWidget {
  const _MissingRow();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: TdSize.sp12),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp8,
              children: [
                _Missing(width: 110, height: 26, radius: TdSize.r8),
                _Missing(width: 150, height: 10, radius: TdSize.rPill),
              ],
            ),
          ),
          _Missing(width: 42, height: 26, radius: TdSize.r8),
        ],
      ),
    );
  }
}

/// An outlined missing value.
class _Missing extends StatelessWidget {
  const _Missing({
    required this.width,
    required this.height,
    required this.radius,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: context.td.dl),
      ),
    );
  }
}

/// The swept dots the reading state draws.
class _LoadingDots extends StatelessWidget {
  const _LoadingDots();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: TdSize.sp8,
      children: [
        for (var index = 0; index < 3; index++)
          const TdDot(kind: DotKind.good, size: 14),
        for (var index = 0; index < 4; index++)
          const TdDot(kind: DotKind.pending, size: 14),
      ],
    );
  }
}

/// The scrim and sheet the add or edit states draw.
class _EditSheet extends StatefulWidget {
  const _EditSheet({super.key, required this.controller, required this.state});

  final StrapAlarmsController controller;
  final StrapAlarmsPageState state;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late int _hour;
  late int _minute;
  late final List<bool> _days;

  @override
  void initState() {
    super.initState();
    final controller = widget.controller;
    final index = controller.editingIndex.value;
    final slot = index == null
        ? null
        : controller.alarms.where((row) => row.index == index).firstOrNull;
    final time = slot?.time ?? StrapAlarmsController.draftTime;
    final parts = time.split(':');
    _hour = int.tryParse(parts.first) ?? 6;
    _minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 30 : 30;
    _days = slot == null
        ? StrapAlarmsCopy.daysOf(StrapAlarmsController.draftDaysMask)
        : StrapAlarmsCopy.daysOf(slot.daysMask);
  }

  String get _time =>
      '${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}';

  String get _mask => [for (final day in _days) day ? '1' : '0'].join();

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final colors = context.td;
    final saving = widget.state == StrapAlarmsPageState.saving;
    final failed = widget.state == StrapAlarmsPageState.saveFailed;
    final editingIndex = controller.editingIndex.value;
    final slot = editingIndex == null
        ? null
        : controller.alarms
              .where((row) => row.index == editingIndex)
              .firstOrNull;
    return TdSheetScope(
      open: true,
      onClose: saving ? null : controller.closeAlarm,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: GestureDetector(
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onTap: saving ? null : controller.closeAlarm,
              child: ColoredBox(color: colors.ink.withValues(alpha: 0.45)),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              height: 440,
              padding: const EdgeInsets.fromLTRB(
                TdSize.sp22,
                TdSize.sp12,
                TdSize.sp22,
                TdSize.sp18,
              ),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(TdSize.rCard),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp12,
                children: [
                  const Center(child: TdGrabHandle()),
                  Row(
                    children: [
                      Text(
                        controller.editingIndex.value == null
                            ? StrapAlarmsCopy.newCaption
                            : StrapAlarmsCopy.editCaption,
                        style: _sans(
                          size: TdSize.fsCaption,
                          weight: TdWeight.fwMedium,
                          color: colors.mut,
                          height: 14 / TdSize.fsCaption,
                        ),
                      ),
                      const Spacer(),
                      TdTap(
                        label: StrapAlarmsCopy.close,
                        onTap: saving ? null : controller.closeAlarm,
                        child: Icon(TdIcons.x, size: 18, color: colors.mut),
                      ),
                    ],
                  ),
                  Container(
                    height: 138,
                    padding: const EdgeInsets.symmetric(vertical: TdSize.sp10),
                    decoration: BoxDecoration(
                      color: colors.well,
                      borderRadius: BorderRadius.circular(TdSize.r22),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: TdSize.sp4,
                      children: [
                        _TimeWheel(
                          values: [
                            for (var step = -1; step <= 1; step++)
                              (_hour + step + 24) % 24,
                          ],
                          onPick: (value) => _edit(() => _hour = value),
                        ),
                        Text(
                          StrapAlarmsCopy.colon,
                          style: _sans(
                            size: TdSize.fsDisplayXs,
                            weight: TdWeight.fwBold,
                            color: colors.ink,
                            height: 51 / TdSize.fsDisplayXs,
                          ),
                        ),
                        _TimeWheel(
                          values: [
                            for (var step = -1; step <= 1; step++)
                              (_minute + step * 5 + 60) % 60,
                          ],
                          onPick: (value) => _edit(() => _minute = value),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      Text(
                        StrapAlarmsCopy.repeatCaption,
                        style: _sans(
                          size: TdSize.fsCaption,
                          weight: TdWeight.fwMedium,
                          color: colors.mut,
                          height: 14 / TdSize.fsCaption,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        StrapAlarmsCopy.pickedLabel(_days),
                        style: _sans(
                          size: TdSize.fsLabel,
                          weight: TdWeight.fwBold,
                          color: colors.acx,
                          height: 17 / TdSize.fsLabel,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var index = 0; index < 7; index++)
                        TdTap(
                          selected: _days[index],
                          onTap: saving
                              ? null
                              : () => _edit(
                                  () => _days[index] = !_days[index],
                                ),
                          child: Container(
                            width: 38,
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _days[index] ? colors.ink : colors.well,
                              borderRadius: BorderRadius.circular(TdSize.rPill),
                            ),
                            child: Text(
                              StrapAlarmsCopy.dayLetters[index],
                              style: _sans(
                                size: TdSize.fsBody,
                                weight: TdWeight.fwBold,
                                color: _days[index] ? colors.bg : colors.mut,
                                height: 18 / TdSize.fsBody,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (failed)
                    Row(
                      spacing: TdSize.sp8,
                      children: [
                        Icon(
                          TdIcons.triangleAlert,
                          size: 16,
                          color: colors.acx,
                        ),
                        Expanded(
                          child: Text(
                            controller.saveError ??
                                StrapAlarmsCopy.strapDidNotAnswer,
                            style: _sans(
                              size: TdSize.fsLabel,
                              weight: TdWeight.fwBold,
                              color: colors.ink,
                              height: 17 / TdSize.fsLabel,
                            ),
                          ),
                        ),
                      ],
                    ),
                  Row(
                    spacing: TdSize.sp8,
                    children: [
                      Expanded(
                        child: TdButton(
                          label: StrapAlarmsCopy.cancel,
                          kind: ButtonKind.secondary,
                          disabled: saving,
                          onPressed: saving ? null : controller.closeAlarm,
                        ),
                      ),
                      Expanded(
                        child: saving
                            ? const TdButton(
                                label: StrapAlarmsCopy.saving,
                                icon: TdIcons.loader,
                                kind: ButtonKind.secondary,
                                disabled: true,
                              )
                            : failed
                            ? TdButton(
                                label: StrapAlarmsCopy.retry,
                                icon: TdIcons.refreshCw,
                                onPressed: () => unawaited(_retry()),
                              )
                            : TdButton(
                                label: StrapAlarmsCopy.save,
                                icon: TdIcons.check,
                                onPressed: () => unawaited(_save()),
                              ),
                      ),
                    ],
                  ),
                  if (slot != null)
                    TdTap(
                      onTap: saving ? null : () => unawaited(_delete(slot)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: TdSize.sp6,
                        children: [
                          Icon(TdIcons.trash2, size: 15, color: colors.mut),
                          Text(
                            StrapAlarmsCopy.deleteAlarm,
                            style: _sans(
                              size: TdSize.fsLabel,
                              weight: TdWeight.fwBold,
                              color: colors.mut,
                              height: 17 / TdSize.fsLabel,
                            ),
                          ),
                        ],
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

  /// A change after a failed write is saved as shown, not as it was sent.
  void _edit(VoidCallback change) {
    widget.controller.clearSaveFailure();
    setState(change);
  }

  Future<void> _retry() async {
    final controller = widget.controller;
    final ok = await controller.retrySave();
    if (ok && mounted) controller.closeAlarm();
  }

  Future<void> _save() async {
    final controller = widget.controller;
    final ok = await controller.saveAlarm(
      index: controller.editingIndex.value,
      time: _time,
      daysMask: _mask,
    );
    if (ok && mounted) controller.closeAlarm();
  }

  Future<void> _delete(StrapAlarm slot) async {
    final controller = widget.controller;
    final ok = await controller.deleteAlarm(slot);
    if (ok && mounted) controller.closeAlarm();
  }
}

/// One three-value time wheel: the neighbours dim, the pick stands.
class _TimeWheel extends StatelessWidget {
  const _TimeWheel({required this.values, required this.onPick});

  final List<int> values;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      width: 84,
      height: 118,
      child: Column(
        children: [
          for (var index = 0; index < values.length; index++)
            TdTap(
              onTap: () => onPick(values[index]),
              child: Container(
                height: index == 1 ? 56 : 31,
                alignment: Alignment.center,
                child: Text(
                  values[index].toString().padLeft(2, '0'),
                  style: _sans(
                    size: index == 1 ? TdSize.fsNum44 : TdSize.fsHand,
                    weight: TdWeight.fwBold,
                    color: index == 1 ? colors.ink : colors.dim,
                    height: index == 1
                        ? 56 / TdSize.fsNum44
                        : 31 / TdSize.fsHand,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The scrim and dialog the delete all confirmation draws.
class _DeleteAllDialog extends StatelessWidget {
  const _DeleteAllDialog({required this.controller});

  final StrapAlarmsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdSheetScope(
      open: true,
      onClose: controller.cancelDeleteAll,
      child: Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTap: controller.cancelDeleteAll,
            child: ColoredBox(color: colors.ink.withValues(alpha: 0.45)),
          ),
        ),
        Center(
          child: TdCard(
            width: 320,
            padding: const EdgeInsets.all(TdSize.sp22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp12,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.ac,
                      borderRadius: BorderRadius.circular(TdSize.rXl),
                    ),
                    child: Icon(TdIcons.trash2, size: 22, color: colors.onac),
                  ),
                ),
                Text(
                  StrapAlarmsCopy.deleteAllTitle,
                  style: _sans(
                    size: TdSize.fsH3,
                    weight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 28 / TdSize.fsH3,
                  ),
                ),
                Text(
                  StrapAlarmsCopy.deleteAllSub,
                  style: _sans(
                    size: TdSize.fsLabel,
                    weight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 17 / TdSize.fsLabel,
                  ),
                ),
                Row(
                  spacing: TdSize.sp8,
                  children: [
                    Expanded(
                      child: TdButton(
                        label: StrapAlarmsCopy.cancel,
                        kind: ButtonKind.secondary,
                        onPressed: controller.cancelDeleteAll,
                      ),
                    ),
                    Expanded(
                      child: TdButton(
                        label: StrapAlarmsCopy.deleteAll,
                        icon: TdIcons.trash2,
                        onPressed: () =>
                            unawaited(controller.confirmDeleteAll()),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
      ),
    );
  }
}

/// The sans text style the page's own labels share.
TextStyle _sans({
  required double size,
  required FontWeight weight,
  required Color color,
  required double height,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
);
