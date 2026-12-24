// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/sport_display.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/modules/day/controllers/day_controller.dart';
import 'package:heliolytics/modules/day/views/day_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The day's activities card: the caption and count, the All entry, and one
/// row per activity. An empty day shows the outlined empty block instead.
class DayActivitiesCard extends StatelessWidget {
  const DayActivitiesCard({super.key, required this.controller});

  final DayController controller;

  // OpenPencil draws the empty block 182 px wide; no single token matches.
  static const double _emptyWidth = TdSize.sp64 * 2 + TdSize.sp40 + TdSize.sp14;

  @override
  Widget build(BuildContext context) => Obx(() => _card(context));

  /// The Rx reads sit inside this Obx, so a late reply redraws the card.
  Widget _card(BuildContext context) {
    final colors = context.td;
    final rows = controller.activityRows;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp18,
        vertical: TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp4,
        children: [
          Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(
                child: Text(
                  controller.isToday ? "TODAY'S ACTIVITIES" : 'ACTIVITIES',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.mut,
                    letterSpacing: TdSize.lsCaps,
                  ),
                ),
              ),
              Text(
                rows.isEmpty ? '—' : '${rows.length}',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwBold,
                  color: colors.mut,
                ),
              ),
              TdPill(
                label: 'All',
                tone: PillTone.well,
                onTap: () => Get.toNamed<void>(Routes.allWorkouts),
              ),
            ],
          ),
          if (rows.isEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: _emptyWidth,
                padding: const EdgeInsets.symmetric(
                  horizontal: TdSize.sp16,
                  vertical: TdSize.sp8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(TdSize.rXl),
                  border: Border.all(
                    color: colors.df,
                    width: TdSize.sp1,
                    strokeAlign: BorderSide.strokeAlignCenter,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  spacing: TdSize.sp5,
                  children: [
                    Icon(
                      TdIcons.footprints,
                      size: TdSize.sp22,
                      color: colors.dim,
                    ),
                    Text(
                      'No activities recorded',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwBold,
                        color: colors.mut,
                        height: 1.5,
                      ),
                    ),
                    Text(
                      'Workouts and auto sessions land here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsXs,
                        fontWeight: TdWeight.fwRegular,
                        color: colors.dim,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            for (var i = 0; i < rows.length; i++)
              _ActivityRow(
                row: rows[i],
                first: i == 0,
                onTap: () => controller.openActivityAt(i),
                onReview: rows[i].suggestion == null
                    ? null
                    : () => controller.reviewSuggestion(rows[i]),
              ),
        ],
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.row,
    required this.first,
    required this.onTap,
    this.onReview,
  });

  final DayActivityRow row;
  final bool first;
  final VoidCallback onTap;
  final VoidCallback? onReview;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp6),
        foregroundDecoration: first
            ? null
            : BoxDecoration(
                border: Border(
                  top: BorderSide(color: colors.line, width: TdSize.sp1),
                ),
              ),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Container(
              width: TdSize.sp40,
              height: TdSize.sp40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: BorderRadius.circular(TdSize.rLg),
              ),
              child: Icon(
                sportIconFor(
                  title: row.title,
                  sportId: row.sportId,
                  sportType: row.sportType,
                ),
                size: TdSize.sp20,
                color: colors.acx,
              ),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp1,
                children: [
                  Text(
                    row.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBodyLg,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                    ),
                  ),
                  Text(
                    '${_kindWord(row.kind)} · ${row.timeText}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              row.durationText,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
              ),
            ),
            if (onReview != null)
              TdPill(
                label: DayCopy.review,
                tone: PillTone.well,
                onTap: onReview,
              ),
            Icon(TdIcons.chevronRight, size: TdSize.sp15, color: colors.dim),
          ],
        ),
      ),
    );
  }

  static String _kindWord(ActivityKind kind) => switch (kind) {
    ActivityKind.workout => 'Workout',
    ActivityKind.auto => 'Auto',
  };
}
