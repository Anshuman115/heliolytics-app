// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/value_fade.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_copy.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';

/// The overnight vitals card: the five readings against the user's own usual
/// band, plus the caption that counts the ones off or missing.
class TodayBodyCard extends StatelessWidget {
  const TodayBodyCard({
    super.key,
    required this.controller,
    required this.onRetry,
    this.stale = false,
    this.caption = TodayCopy.body,
    this.height,
  });

  final TodayController controller;

  /// Reads the page's failed parts again.
  final VoidCallback onRetry;

  /// The card's caption; the Moments frames write BODY THIS MORNING or
  /// BODY TODAY.
  final String caption;

  /// The Moments frames draw the card 79 tall.
  final double? height;

  /// Shows the day the readings belong to instead of the summary, and draws
  /// the readings quieter.
  final bool stale;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    return switch (controller.bodyStatus.value) {
      TodayBodyStatus.loading => const TodayBodySkeleton(),
      TodayBodyStatus.failed => _error(context),
      TodayBodyStatus.ready => _readings(context),
    };
  }

  Widget _readings(BuildContext context) {
    final td = context.td;
    final summary = stale ? controller.displayedShortDay : _summary();
    return TodayCard(
      height: height,
      padding: const EdgeInsets.symmetric(
        vertical: TodayCard.supportingVertical,
        horizontal: TdSize.sp14,
      ),
      gap: TodayCard.supportingGap,
      children: [
        TodayHead(
          minHeight: TdSize.sp13,
          children: [
            TodayCaption(caption),
            ValueFade(
              entity: controller.displayedDayKey,
              value: summary,
              child: Text(
                summary,
                style: todaySans(
                  size: TdSize.fsXs,
                  weight: TdWeight.fwBold,
                  color: stale ? td.mut : td.acx,
                ),
              ),
            ),
          ],
        ),
        TodaySignalTiles(
          roomy: true,
          faded: stale,
          tiles: [
            for (final vital in controller.vitals)
              (
                label: TodayCopy.vitalLabel(vital.vital.name),
                value: _value(vital),
                tone: switch (vital.status) {
                  TodayVitalStatus.missing => SignalTone.missing,
                  TodayVitalStatus.low ||
                  TodayVitalStatus.high => SignalTone.accent,
                  TodayVitalStatus.within ||
                  TodayVitalStatus.baseline => SignalTone.normal,
                },
              ),
          ],
        ),
      ],
    );
  }

  /// The card when the vitals failed on their own: the same head with a retry
  /// entry and one quiet line saying what happened.
  Widget _error(BuildContext context) {
    final td = context.td;
    return TodayCard(
      gap: TdSize.sp6,
      children: [
        TodayHead(
          minHeight: TdSize.sp18 + TdSize.sp1,
          children: [
            const TodayCaption(TodayCopy.body),
            TodayInkChip(
              label: TodayCopy.retryAction,
              onTap: onRetry,
            ),
          ],
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: TdSize.sp40 - TdSize.sp6,
          ),
          child: Row(
            spacing: TdSize.sp8,
            children: [
              Icon(TdIcons.cloudOff, size: TdSize.sp16, color: td.dim),
              Expanded(
                child: Text(
                  TodayCopy.couldNotLoadBody,
                  style: todaySans(size: TdSize.fsSm, color: td.mut),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _summary() => switch (controller.bodySummary) {
    TodayBodySummary.inRange => TodayCopy.inRange,
    TodayBodySummary.off => TodayCopy.off(controller.offVitalCount),
    TodayBodySummary.missing => TodayCopy.missing(controller.missingVitalCount),
    TodayBodySummary.baseline => TodayCopy.noBaseline,
  };

  /// The value as OpenPencil writes it: the unit for SpO2 and an arrow for a reading
  /// outside its band.
  static String? _value(TodayVitalRead vital) {
    final value = vital.value;
    if (value == null) return null;
    final unit = vital.vital == TodayVital.spo2 ? TodayCopy.percentSuffix : '';
    final arrow = switch (vital.status) {
      TodayVitalStatus.low => '\u2193',
      TodayVitalStatus.high => '\u2191',
      TodayVitalStatus.within ||
      TodayVitalStatus.baseline ||
      TodayVitalStatus.missing => '',
    };
    return '$value$unit$arrow';
  }
}

/// The vitals card while its own request is out: five empty tiles.
class TodayBodySkeleton extends StatelessWidget {
  const TodayBodySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdLoading(
      child: TodayCard(
        minHeight: TdSize.sp40 + TdSize.sp40,
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp10,
          horizontal: TdSize.sp14,
        ),
        children: [
          TodayHead(
            minHeight: TdSize.sp13,
            children: [
              const TodayCaption(TodayCopy.body),
              // The loading root already says it.
              ExcludeSemantics(
                child: Text(
                  TodayCopy.loading,
                  style: todaySans(
                    size: TdSize.fsXs,
                    weight: TdWeight.fwBold,
                    color: td.mut,
                  ),
                ),
              ),
            ],
          ),
          Row(
            spacing: TdSize.sp6,
            children: [
              for (var i = 0; i < 5; i++)
                const Expanded(child: _TileSkeleton()),
            ],
          ),
        ],
      ),
    );
  }
}

class _TileSkeleton extends StatelessWidget {
  const _TileSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: TdSize.sp40 + TdSize.sp2,
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp8,
        TdSize.sp7,
        TdSize.sp7,
        TdSize.sp6,
      ),
      decoration: BoxDecoration(
        color: context.td.well,
        borderRadius: BorderRadius.circular(TdSize.rLg),
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp4,
        children: [
          TdSkeleton(
            width: TdSize.sp26,
            height: TdSize.sp6,
            radius: TdSize.rBarLg,
            tone: SkeletonTone.dl,
          ),
          TdSkeleton(
            width: TdSize.sp32 + TdSize.sp2,
            height: TdSize.sp9,
            radius: TdSize.rPill,
            tone: SkeletonTone.dl,
          ),
        ],
      ),
    );
  }
}
