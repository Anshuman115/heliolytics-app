// ignore_for_file: deprecated_member_use

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/health_metrics/controllers/time_to_recover_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/time_to_recover_copy.dart';

/// The hero card of one state: the hours left, the word Ready, the pending
/// number of a day with nothing to count.
class TimeToRecoverHero extends StatelessWidget {
  const TimeToRecoverHero({
    super.key,
    required this.controller,
    required this.state,
  });

  final TimeToRecoverController controller;
  final TimeToRecoverPageState state;

  @override
  Widget build(BuildContext context) => Obx(() => _card(context));

  /// The Rx reads sit inside this Obx, so a late reply redraws the card.
  Widget _card(BuildContext context) {
    final td = context.td;
    final dayHeader = TimeToRecoverCopy.dayHeader(controller.dayKey.value);
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        // OpenPencil leaves 8 above and below the word Ready, and 6 around the
        // number of the other states.
        spacing: state == TimeToRecoverPageState.recovered
            ? TdSize.sp8
            : TdSize.sp6,
        children: switch (state) {
          TimeToRecoverPageState.hoursLeft => _hoursLeft(td, dayHeader),
          TimeToRecoverPageState.offline => _hoursLeft(
            td,
            dayHeader,
            note: TimeToRecoverCopy.savedCopy,
          ),
          TimeToRecoverPageState.recovered => _recovered(
            td,
            switch (controller.readyAt) {
              final readyAt? => TimeToRecoverCopy.dayHeaderOf(readyAt),
              null => dayHeader,
            },
          ),
          TimeToRecoverPageState.perWorkout => _perWorkout(td, dayHeader),
          TimeToRecoverPageState.noWorkout => _noWorkout(td, dayHeader),
          TimeToRecoverPageState.loading ||
          TimeToRecoverPageState.failed => _failed(td),
        },
      ),
    );
  }

  List<Widget> _hoursLeft(TdColors td, String dayHeader, {String? note}) {
    final hours = controller.hoursLeft;
    final readyAt = controller.readyAt;
    final line = note ?? controller.note;
    return [
      _captionRow(td, TimeToRecoverCopy.caption, dayHeader),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Number(
            value: hours?.toString(),
            unit: TimeToRecoverCopy.hoursLeftUnit,
          ),
          const Spacer(),
          if (readyAt != null) _ReadyByChip(readyAt: readyAt),
        ],
      ),
      if (line != null)
        Align(alignment: Alignment.centerRight, child: TdHandNote(line)),
    ];
  }

  List<Widget> _recovered(TdColors td, String dayHeader) {
    final readyAt = controller.readyAt;
    return [
      _captionRow(td, TimeToRecoverCopy.caption, dayHeader),
      Text(
        TimeToRecoverCopy.readyWord,
        maxLines: 1,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsDisplay,
          fontWeight: TdWeight.fwBold,
          color: td.ink,
          height: 0.96,
          letterSpacing: -6,
        ),
      ),
      Row(
        children: [
          if (readyAt != null)
            _StatusChip(
              icon: TdIcons.check,
              label: TimeToRecoverCopy.recoveredChip(readyAt),
            ),
          const SizedBox(width: TdSize.sp10),
          const Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: TdHandNote(TimeToRecoverCopy.goodToGo),
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _perWorkout(TdColors td, String dayHeader) {
    final readyAt = controller.readyAt;
    return [
      _captionRow(td, TimeToRecoverCopy.caption, dayHeader),
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _Number(
            value: controller.hoursLeft?.toString(),
            unit: TimeToRecoverCopy.hoursLeftUnit,
            size: TdSize.fsDisplaySm,
          ),
          const Spacer(),
          if (readyAt != null)
            _StatusChip(
              icon: TdIcons.hourglass,
              label: TimeToRecoverCopy.readyChip(readyAt),
            ),
        ],
      ),
    ];
  }

  List<Widget> _noWorkout(TdColors td, String dayHeader) {
    return [
      _captionRow(td, TimeToRecoverCopy.caption, dayHeader),
      const Row(
        children: [
          _PendingNumber(width: 80),
          Spacer(),
          _DashedChip(
            label: TimeToRecoverCopy.noRecentWorkout,
            icon: TdIcons.moon,
          ),
        ],
      ),
      const Align(
        alignment: Alignment.centerRight,
        child: TdHandNote(TimeToRecoverCopy.restCountsToo),
      ),
    ];
  }

  List<Widget> _failed(TdColors td) => [
    _captionRow(td, TimeToRecoverCopy.caption, HealthMetricsCopy.dash),
    const _PendingNumber(width: 128),
  ];
}

/// The card's head: its caption and the day on the right.
class _CaptionRow extends StatelessWidget {
  const _CaptionRow({required this.caption, required this.right});

  final String caption;
  final String right;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          caption,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwMedium,
            color: td.mut,
            letterSpacing: 1,
          ),
        ),
        Text(
          right,
          maxLines: 1,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwRegular,
            color: td.mut,
          ),
        ),
      ],
    );
  }
}

Widget _captionRow(TdColors td, String caption, String right) =>
    _CaptionRow(caption: caption, right: right);

/// The hours left and its unit, at the hero's size.
class _Number extends StatelessWidget {
  const _Number({
    required this.value,
    required this.unit,
    this.size = TdSize.fsHero,
  });

  final String? value;
  final String unit;
  final double size;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: TdSize.sp5,
      children: [
        Text(
          value ?? HealthMetricsCopy.dash,
          maxLines: 1,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: size,
            fontWeight: TdWeight.fwBold,
            color: td.ink,
            height: 0.95,
          ),
        ),
        Text(
          unit,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsTitleSm,
            fontWeight: TdWeight.fwSemibold,
            color: td.mut,
          ),
        ),
      ],
    );
  }
}

/// The 118 x 86 accent chip: the ready-by clock with its weekday.
class _ReadyByChip extends StatelessWidget {
  const _ReadyByChip({required this.readyAt});

  final DateTime readyAt;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp14,
        vertical: TdSize.sp10,
      ),
      decoration: BoxDecoration(
        color: td.ac,
        borderRadius: BorderRadius.circular(TdSize.rChip),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp2,
        children: [
          Text(
            TimeToRecoverCopy.readyBy,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwMedium,
              color: td.onac,
              letterSpacing: 1,
            ),
          ),
          Text(
            TimeToRecoverCopy.clock(readyAt),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsNum34,
              fontWeight: TdWeight.fwBold,
              color: td.onac,
              height: 1,
            ),
          ),
          Text(
            TimeToRecoverCopy.weekday(readyAt),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwRegular,
              color: td.onac,
            ),
          ),
        ],
      ),
    );
  }
}

/// The 32 px accent chip with an icon: Recovered 05:52, Ready Tue 05:52.
class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp11),
      decoration: BoxDecoration(
        color: td.ac,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp6,
        children: [
          Icon(icon, size: 16, color: td.onac),
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBody,
              fontWeight: TdWeight.fwMedium,
              color: td.onac,
            ),
          ),
        ],
      ),
    );
  }
}

/// The dashed chip of a day with no workout.
class _DashedChip extends StatelessWidget {
  const _DashedChip({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return DottedBorder(
      options: RoundedRectDottedBorderOptions(
        radius: const Radius.circular(TdSize.rPill),
        strokeWidth: 1,
        color: td.df,
        dashPattern: const [3, 3],
        padding: EdgeInsets.zero,
      ),
      child: SizedBox(
        height: 32,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: TdSize.sp11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: TdSize.sp6,
            children: [
              Icon(icon, size: 16, color: td.mut),
              Text(
                label,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwSemibold,
                  color: td.mut,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two pale bars in place of a number the page has nothing for yet.
class _PendingNumber extends StatelessWidget {
  const _PendingNumber({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    Widget bar() => Container(
      width: width,
      height: 16,
      decoration: BoxDecoration(
        color: td.dl,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
    );
    return SizedBox(
      height: 88,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          bar(),
          const SizedBox(height: 8),
          bar(),
        ],
      ),
    );
  }
}

/// The window card: the hour dots that fill as the window passes, and the
/// line that says which workout set it.
class TimeToRecoverWindowCard extends StatelessWidget {
  const TimeToRecoverWindowCard({
    super.key,
    required this.controller,
    required this.state,
  });

  final TimeToRecoverController controller;
  final TimeToRecoverPageState state;

  /// OpenPencil's empty dot count on a day with no workout, which the route cannot
  /// size because it serves no window.
  static const int placeholderHours = 22;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final window = controller.windowHours;
    final noWorkout = state == TimeToRecoverPageState.noWorkout;
    final done = controller.hoursDone;
    final count = noWorkout ? placeholderHours : window ?? 0;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          if (noWorkout)
            _captionRow(td, TimeToRecoverCopy.windowCaption(null), '')
          else
            _captionRow(
              td,
              TimeToRecoverCopy.windowCaption(window),
              done == null ? '' : TimeToRecoverCopy.hoursDone(done),
            ),
          _HourDots(count: count, done: done ?? 0),
          if (_line() != null)
            Text(
              _line()!,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            ),
        ],
      ),
    );
  }

  String? _line() => switch (state) {
    TimeToRecoverPageState.hoursLeft ||
    TimeToRecoverPageState.offline => switch (controller.sourceWorkout) {
      final workout? => TimeToRecoverCopy.afterWorkout(
        workout.title,
        workout.endedAt,
      ),
      null => null,
    },
    TimeToRecoverPageState.recovered => switch (controller.readyAt) {
      final readyAt? => TimeToRecoverCopy.since(readyAt),
      null => null,
    },
    TimeToRecoverPageState.noWorkout => TimeToRecoverCopy.showsAfterNext,
    TimeToRecoverPageState.loading ||
    TimeToRecoverPageState.failed ||
    TimeToRecoverPageState.perWorkout => null,
  };
}

/// The hour dots, eleven to a line: a filled dot for each hour used, a hollow
/// one for each hour still to go.
class _HourDots extends StatelessWidget {
  const _HourDots({required this.count, required this.done});

  final int count;
  final int done;

  static const int _perLine = 11;

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: TdSize.sp6,
      children: [
        for (var start = 0; start < count; start += _perLine)
          Row(
            spacing: TdSize.sp6,
            children: [
              for (
                var index = start;
                index < start + _perLine && index < count;
                index++
              )
                TdDot(kind: index < done ? DotKind.good : DotKind.empty),
            ],
          ),
      ],
    );
  }
}

/// The recent workouts row, and the workout behind the served values above it.
class TimeToRecoverListCard extends StatelessWidget {
  const TimeToRecoverListCard({
    super.key,
    required this.controller,
    required this.showSource,
    this.openable = true,
  });

  /// False on the saved copy, which cannot open the list.
  final bool openable;

  final TimeToRecoverController controller;
  final bool showSource;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final source = showSource ? controller.sourceWorkout : null;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (source != null) ...[
            _Row(
              icon: TimeToRecoverCopy.iconFor(source.title),
              title: source.title,
              right: TimeToRecoverCopy.weekday(source.endedAt),
              value: TimeToRecoverCopy.clock(source.endedAt),
            ),
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(vertical: TdSize.sp4),
              color: td.line,
            ),
          ],
          _Row(
            icon: TdIcons.dumbbell,
            title: TimeToRecoverCopy.recentWorkouts,
            value: controller.workouts.length.toString(),
            chevron: openable,
            onTap: openable ? controller.toggleWorkouts : null,
          ),
        ],
      ),
    );
  }
}

/// One 44 px list row: its icon, its name, and the value or time on the right.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.value,
    this.right,
    this.chevron = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? value;

  /// The weekday before [value], as a workout row writes it.
  final String? right;
  final bool chevron;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdTap(
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Icon(icon, size: 20, color: td.acx),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwSemibold,
                  color: td.ink,
                ),
              ),
            ),
            if (right != null)
              Text(
                '$right ${value ?? ''}',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwRegular,
                  color: td.mut,
                ),
              )
            else if (value != null)
              Text(
                value!,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwRegular,
                  color: td.mut,
                ),
              ),
            if (chevron) Icon(TdIcons.chevronRight, size: 16, color: td.mut),
          ],
        ),
      ),
    );
  }
}

/// The workouts card each row's own window fills, with the line under it.
class TimeToRecoverWorkoutsCard extends StatelessWidget {
  const TimeToRecoverWorkoutsCard({super.key, required this.controller});

  final TimeToRecoverController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final rows = controller.workoutRows;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TdCard(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp20,
            TdSize.sp16,
            TdSize.sp20,
            TdSize.sp8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(
                height: 19,
                child: _CaptionRow(
                  caption: 'RECENT WORKOUTS',
                  right: TimeToRecoverCopy.onItsOwn,
                ),
              ),
              for (final row in rows) _WorkoutRow(row: row),
            ],
          ),
        ),
        Row(
          spacing: TdSize.sp8,
          children: [
            Icon(TdIcons.info, size: 15, color: td.mut),
            Text(
              TimeToRecoverCopy.longestSetsTime,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// One 74 px workout: its sport, its window line, the hours left and the
/// share of the window already used.
class _WorkoutRow extends StatelessWidget {
  const _WorkoutRow({required this.row});

  final RecoveryWorkoutRow row;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final share = row.done
        ? 1.0
        : (row.windowHours - (row.hoursLeft ?? 0)) / row.windowHours;
    return Container(
      height: 74,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: td.line)),
      ),
      padding: const EdgeInsets.only(top: TdSize.sp11, bottom: TdSize.sp12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Row(
            spacing: TdSize.sp10,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: td.well,
                  borderRadius: BorderRadius.circular(TdSize.rLg),
                ),
                child: Icon(
                  TimeToRecoverCopy.iconFor(row.title),
                  size: 18,
                  color: td.acx,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.isAuto
                          ? '${row.title}${TimeToRecoverCopy.dot}auto'
                          : row.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBodyLg,
                        fontWeight: TdWeight.fwSemibold,
                        color: td.ink,
                      ),
                    ),
                    Text(
                      TimeToRecoverCopy.ended(row.endedAt, row.windowHours),
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwRegular,
                        color: td.mut,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                TimeToRecoverCopy.status(row.hoursLeft),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwSemibold,
                  color: td.ink,
                ),
              ),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(TdSize.rBarLg),
            child: SizedBox(
              height: 6,
              child: Stack(
                children: [
                  Positioned.fill(child: ColoredBox(color: td.well)),
                  FractionallySizedBox(
                    widthFactor: share.clamp(0, 1),
                    child: ColoredBox(color: row.done ? td.dg : td.ac),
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

/// The three loading cards of the row.
class TimeToRecoverSkeleton extends StatelessWidget {
  const TimeToRecoverSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final color = td.dl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp10,
            children: [
              TdSkeleton(
                width: 120,
                height: 16,
                radius: TdSize.rPill,
                color: color,
              ),
              TdSkeleton(
                width: 128,
                height: 58,
                radius: TdSize.rPill,
                color: color,
              ),
              TdSkeleton(
                width: 288,
                height: 10,
                radius: TdSize.rPill,
                color: color,
              ),
              TdSkeleton(
                width: 200,
                height: 10,
                radius: TdSize.rPill,
                color: color,
              ),
            ],
          ),
        ),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp6,
            children: [
              for (var line = 0; line < 2; line++)
                Row(
                  spacing: TdSize.sp6,
                  children: [
                    for (var index = 0; index < 11; index++)
                      const TdDot(kind: DotKind.empty),
                  ],
                ),
            ],
          ),
        ),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp12,
            children: [
              TdSkeleton(
                width: 288,
                height: 10,
                radius: TdSize.rPill,
                color: color,
              ),
              TdSkeleton(
                width: 288,
                height: 10,
                radius: TdSize.rPill,
                color: color,
              ),
              TdSkeleton(
                width: 200,
                height: 10,
                radius: TdSize.rPill,
                color: color,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The failed row's card under the notice: pale dashes and the empty line.
class TimeToRecoverStatusCard extends StatelessWidget {
  const TimeToRecoverStatusCard({super.key});

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Row(
            spacing: TdSize.sp4,
            children: [
              for (var index = 0; index < 11; index++)
                Expanded(
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: td.dl,
                      borderRadius: BorderRadius.circular(TdSize.rXs),
                    ),
                  ),
                ),
            ],
          ),
          Text(
            TimeToRecoverCopy.nothingToShow,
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
}

/// The 48 px Start workout button of a day with no workout.
class StartWorkoutButton extends StatelessWidget {
  const StartWorkoutButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: td.well,
          borderRadius: BorderRadius.circular(TdSize.rButton),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp8,
          children: [
            Icon(TdIcons.play, size: 18, color: td.ink),
            Text(
              TimeToRecoverCopy.startWorkout,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitleSm,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The page's card: 20 px sides, 18 px top and bottom, a round corner.
class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp18,
      ),
      child: child,
    );
  }
}
