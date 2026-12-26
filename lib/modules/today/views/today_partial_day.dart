// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/wear_segments.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_copy.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';

/// The partial-day strip above the day's cards: the watch tile, the worn time
/// and the Why entry that opens the explained sheet.
class TodayPartialDayStrip extends StatelessWidget {
  const TodayPartialDayStrip({super.key, required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final worn = controller.partialWornMin;
    final span = controller.partialSpanMin ?? worn;
    if (worn == null || span == null) return const SizedBox.shrink();
    return TodayCard(
      radius: TdSize.r22,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp12,
      ),
      gap: 0,
      children: [
        Row(
          spacing: TdSize.sp10,
          children: [
            Container(
              width: TdSize.sp24 + TdSize.sp10,
              height: TdSize.sp24 + TdSize.sp10,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: td.ac,
                borderRadius: BorderRadius.circular(TdSize.rLg),
              ),
              child: Icon(TdIcons.watch, size: TdSize.sp18, color: td.onac),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp1,
                children: [
                  Text(
                    TodayCopy.partialDay,
                    style: todaySans(
                      size: TdSize.fsLabel,
                      weight: TdWeight.fwBold,
                      color: td.ink,
                    ),
                  ),
                  Text(
                    TodayCopy.partialWornSoFar(worn, span),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: todaySans(size: TdSize.fsXs, color: td.mut),
                  ),
                ],
              ),
            ),
            TdTap(
              onTap: controller.showPartialDaySheet,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: TdSize.sp7,
                  horizontal: TdSize.sp11,
                ),
                decoration: BoxDecoration(
                  color: td.ink,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
                child: Text(
                  TodayCopy.why,
                  style: todaySans(
                    size: TdSize.fsXs,
                    weight: TdWeight.fwBold,
                    color: td.bg,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The explained sheet: worn time, the day's timeline, what it lowers and the
/// threshold that makes a day partial.
class TodayPartialDaySheet extends StatelessWidget {
  const TodayPartialDaySheet({super.key, required this.controller});

  final TodayController controller;

  /// OpenPencil draws the sheet 420 tall.
  static const double _minHeight = 420;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final worn = controller.partialWornMin ?? 0;
    final span = controller.partialSpanMin ?? worn;
    final threshold = controller.partialThresholdMin ?? 0;
    final segments = controller.partialSegments;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _minHeight),
      child: TdCard(
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp22,
          TdSize.sp16,
          TdSize.sp22,
          TdSize.sp18,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp12,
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
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: TdSize.sp15),
                  child: Row(
                    children: [
                      Text(
                        TodayCopy.partialCaps,
                        style: todaySans(
                          size: TdSize.fsCaption,
                          weight: TdWeight.fwMedium,
                          color: td.mut,
                          letterSpacing: TdSize.lsCaps,
                        ),
                      ),
                      const Spacer(),
                      Icon(TdIcons.info, size: TdSize.sp15, color: td.mut),
                    ],
                  ),
                ),
                Text(
                  TodayCopy.partialWornTitle(worn, span),
                  style: todaySans(
                    size: TdSize.fsH2,
                    weight: TdWeight.fwBold,
                    color: td.ink,
                    letterSpacing: -0.6,
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: TdSize.sp20 + TdSize.sp10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: TdSize.sp5,
                    children: [
                      _WearBar(segments: segments),
                      _WearLabels(segments: segments),
                    ],
                  ),
                ),
                Text(
                  TodayCopy.whatItLowers,
                  style: todaySans(
                    size: TdSize.fsXs,
                    weight: TdWeight.fwMedium,
                    color: td.mut,
                    letterSpacing: TdSize.lsCaps,
                  ),
                ),
                const Wrap(
                  spacing: TdSize.sp6,
                  runSpacing: TdSize.sp6,
                  children: [
                    _LoweredChip(TodayCopy.stepsChip),
                    _LoweredChip(TodayCopy.caloriesChip),
                  ],
                ),
                Text(
                  TodayCopy.onlyWornTime,
                  style: todaySans(size: TdSize.fsSm, color: td.mut),
                ),
                Text(
                  TodayCopy.whenPartial,
                  style: todaySans(
                    size: TdSize.fsXs,
                    weight: TdWeight.fwMedium,
                    color: td.mut,
                    letterSpacing: TdSize.lsCaps,
                  ),
                ),
                Text(
                  TodayCopy.partialUnder(threshold),
                  style: todaySans(size: TdSize.fsSm, color: td.mut),
                ),
                TdButton(
                  label: TodayCopy.gotIt,
                  height: TdSize.sp40 + TdSize.sp4,
                  radius: TdSize.rXl,
                  onPressed: controller.closePartialDaySheet,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The day's segment timeline: worn in `dg`, charging in `ac`, off in `well`.
class _WearBar extends StatelessWidget {
  const _WearBar({required this.segments});

  final List<WearSegment> segments;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    if (segments.isEmpty) {
      return Container(
        height: TdSize.sp14,
        decoration: BoxDecoration(
          color: td.well,
          borderRadius: BorderRadius.circular(TdSize.rXs),
        ),
      );
    }
    return SizedBox(
      height: TdSize.sp14,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: TdSize.sp3,
        children: [
          for (final segment in segments)
            Expanded(
              flex: _segmentMinutes(segment).clamp(1, 1440),
              child: Container(
                height: TdSize.sp14,
                decoration: BoxDecoration(
                  color: switch (segment.state) {
                    'charging' => td.ac,
                    'off' => td.well,
                    _ => td.dg,
                  },
                  borderRadius: BorderRadius.circular(TdSize.rXs),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WearLabels extends StatelessWidget {
  const _WearLabels({required this.segments});

  final List<WearSegment> segments;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final labels = <String>[];
    if (segments.isNotEmpty) {
      labels.add(segments.first.start);
      for (var index = 1; index < segments.length; index++) {
        final segment = segments[index];
        if (segment.state == 'charging') {
          labels.add('${TodayCopy.chargingLabel} ${segment.start}');
        } else if (segment.state == 'off') {
          labels.add('${TodayCopy.offLabel} ${segment.start}');
        }
      }
      labels.add(segments.last.end);
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: TdSize.sp11),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final label in labels)
            Flexible(
              child: Text(
                label,
                style: todaySans(size: TdSize.fsTiny, color: td.mut),
              ),
            ),
        ],
      ),
    );
  }
}

class _LoweredChip extends StatelessWidget {
  const _LoweredChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp5,
        horizontal: TdSize.sp10,
      ),
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp4,
        children: [
          Icon(TdIcons.arrowDownRight, size: TdSize.sp11, color: td.ink),
          Text(
            label,
            style: todaySans(
              size: TdSize.fsXs,
              weight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
        ],
      ),
    );
  }
}

int _segmentMinutes(WearSegment segment) {
  final start = _toMinutes(segment.start);
  final end = _toMinutes(segment.end);
  final diff = end - start;
  return diff < 0 ? 0 : diff;
}

int _toMinutes(String time) {
  final parts = time.split(':');
  if (parts.length < 2) return 0;
  final hour = int.tryParse(parts[0]) ?? 0;
  final minute = int.tryParse(parts[1]) ?? 0;
  return hour * 60 + minute;
}
