// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/sport_display.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/modules/workouts/controllers/sport_chooser_controller.dart';
import 'package:heliolytics/modules/workouts/views/sport_chooser_copy.dart';
import 'package:heliolytics/modules/workouts/views/sport_chooser_cta.dart';

/// The usual sports: the big one with its last workout and two tiles, each
/// opening Ready at once.
class SportUsualCard extends StatelessWidget {
  const SportUsualCard({super.key, required this.controller});

  final SportChooserController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final usual = controller.usual;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp16,
        vertical: TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: TdSize.sp4),
            child: Row(
              children: [
                Text(SportChooserCopy.usual, style: _captionStyle(colors)),
                const Spacer(),
                Text(SportChooserCopy.usualNote, style: _captionStyle(colors)),
              ],
            ),
          ),
          _MainUsual(item: usual.first, controller: controller),
          if (usual.length > 1)
            Row(
              spacing: TdSize.sp8,
              children: [
                for (final item in usual.skip(1))
                  Expanded(
                    child: _MiniUsual(item: item, controller: controller),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  static TextStyle _captionStyle(TdColors colors) => TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsCaption,
    fontWeight: TdWeight.fwMedium,
    color: colors.mut,
    height: 14 / TdSize.fsCaption,
  );
}

class _MainUsual extends StatelessWidget {
  const _MainUsual({required this.item, required this.controller});

  final SportUsual item;
  final SportChooserController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: () => _open(controller, item.sport),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.ac,
              borderRadius: BorderRadius.circular(TdSize.r17),
            ),
            child: Icon(
              sportIconFor(title: item.sport.name, sportId: item.sport.id),
              size: 24,
              color: colors.onac,
            ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  item.sport.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsHand,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 31 / TdSize.fsHand,
                  ),
                ),
                Text(
                  usualLine(item),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 15 / TdSize.fsSm,
                  ),
                ),
              ],
            ),
          ),
          Icon(TdIcons.chevronRight, size: 20, color: colors.mut),
        ],
      ),
    );
  }
}

class _MiniUsual extends StatelessWidget {
  const _MiniUsual({required this.item, required this.controller});

  final SportUsual item;
  final SportChooserController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: () => _open(controller, item.sport),
      child: Container(
        height: 48,
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp10,
          TdSize.sp8,
          TdSize.sp6,
          TdSize.sp8,
        ),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rXl),
        ),
        child: Row(
          spacing: TdSize.sp6,
          children: [
            Icon(
              sportIconFor(title: item.sport.name, sportId: item.sport.id),
              size: 14,
              color: colors.acx,
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.sport.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      height: 18 / TdSize.fsBody,
                    ),
                  ),
                  Text(
                    usualLine(item),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.ink,
                borderRadius: BorderRadius.circular(TdSize.rPill),
              ),
              child: Icon(TdIcons.play, size: 13, color: colors.bg),
            ),
          ],
        ),
      ),
    );
  }
}

/// A usual row's chevron or play mark: choose it and open its Ready page.
void _open(SportChooserController controller, Sport sport) {
  controller.select(sport);
  openReady(sport);
}

/// The weekday and summary OpenPencil puts under a usual sport.
String usualLine(SportUsual item) {
  final weekday =
      SportChooserCopy.weekdayShort[item.last.startedAt.weekday - 1];
  return '$weekday${SportChooserCopy.separator}${_summary(item)}';
}

String _summary(SportUsual item) {
  final last = item.last;
  if (item.sport.family == SportFamily.distance && last.distanceM != null) {
    return SportChooserCopy.distanceIn(
      last.distanceM!,
      _duration(last.durationSec),
    );
  }
  if (item.sport.family == SportFamily.strengthIntervals && last.sets != null) {
    return SportChooserCopy.sets(last.sets!);
  }
  return SportChooserCopy.minutes(last.durationSec ~/ 60);
}

String _duration(int seconds) {
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final rest = (seconds % 60).toString().padLeft(2, '0');
  if (hours == 0) return '$minutes:$rest';
  return '$hours:${minutes.toString().padLeft(2, '0')}:$rest';
}
