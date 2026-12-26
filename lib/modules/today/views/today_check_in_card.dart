// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/modules/today/views/today_check_in_copy.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';

/// The check-in card: the Feel scale with its five states. A tap changes the
/// answer directly; there is no separate edit or save mode.
class TodayCheckInCard extends StatelessWidget {
  const TodayCheckInCard({
    super.key,
    required this.controller,
    required this.onRetry,
  });

  final CheckInController controller;

  /// Reads the page's failed parts again.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final phase = controller.phase;
      if (phase == CheckInPhase.loadFailed) return _loadFailedCard(context);
      return _scaleCard(context, phase);
    });
  }

  Widget _loadFailedCard(BuildContext context) {
    final td = context.td;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp6,
      children: [
        TodayHead(
          minHeight: TdSize.sp18 + TdSize.sp1,
          children: [
            const TodayCaption(TodayCheckInCopy.checkInCaption),
            TodayInkChip(label: TodayCheckInCopy.retry, onTap: onRetry),
          ],
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: TdSize.sp28 + TdSize.sp6,
          ),
          child: Row(
            spacing: TdSize.sp8,
            children: [
              Icon(TdIcons.cloudOff, size: TdSize.sp16, color: td.mut),
              Expanded(
                child: Text(
                  TodayCheckInCopy.loadFailed,
                  style: todaySans(size: TdSize.fsSm, color: td.mut),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _scaleCard(BuildContext context, CheckInPhase phase) {
    final score = controller.score;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp6,
      children: [
        TodayHead(
          minHeight: phase == CheckInPhase.saveFailed
              ? TdSize.sp16 + TdSize.sp1
              : TdSize.sp13,
          children: [
            const TodayCaption(TodayCheckInCopy.checkInCaption),
            _HeadAction(phase: phase, controller: controller),
          ],
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: TdSize.sp40 + TdSize.sp3,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final choice in TodayCheckInCopy.scale)
                _Choice(
                  score: choice.$1,
                  label: choice.$2,
                  selected: score == choice.$1,
                  saving: phase == CheckInPhase.saving,
                  onTap: () => controller.answer(choice.$1),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeadAction extends StatelessWidget {
  const _HeadAction({required this.phase, required this.controller});

  final CheckInPhase phase;
  final CheckInController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final answeredAt = controller.answeredAt;
    return switch (phase) {
      CheckInPhase.howDoYouFeel => Text(
        TodayCheckInCopy.notScored,
        style: todaySans(size: TdSize.fsXs, color: td.mut),
      ),
      CheckInPhase.answered => Text(
        answeredAt == null
            ? ''
            : '${TodayCheckInCopy.savedPrefix} ${TodayCheckInCopy.clock(answeredAt)}',
        style: todaySans(size: TdSize.fsXs, color: td.mut),
      ),
      CheckInPhase.saveFailed => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.cloudOff, size: TdSize.sp12, color: td.ink),
          Text(
            TodayCheckInCopy.notSaved,
            style: todaySans(
              size: TdSize.fsXs,
              weight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
          _CheckInChip(
            label: TodayCheckInCopy.retry,
            icon: TdIcons.rotateCw,
            height: (TdSize.sp16 + TdSize.sp1),
            onTap: controller.retry,
          ),
        ],
      ),
      CheckInPhase.saving => Text(
        TodayCheckInCopy.saving,
        style: todaySans(size: TdSize.fsXs, color: td.mut),
      ),
      CheckInPhase.offlineQueued => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.wifiOff, size: TdSize.sp12, color: td.mut),
          Text(
            TodayCheckInCopy.sendsWhenOnline,
            style: todaySans(size: TdSize.fsXs, color: td.mut),
          ),
        ],
      ),
      CheckInPhase.loadFailed => const SizedBox.shrink(),
    };
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.score,
    required this.label,
    required this.selected,
    required this.saving,
    required this.onTap,
  });

  final int score;
  final String label;
  final bool selected;
  final bool saving;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final filled = selected && !saving;
    final waiting = selected && saving;
    final border = filled
        ? td.ac
        : waiting
        ? td.acx
        : td.dl;
    return TdTap(
      selected: selected,
      onTap: onTap,
      child: SizedBox(
        width: TdSize.sp40 + TdSize.sp8,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp4,
          children: [
            Container(
              width: TdSize.sp28,
              height: TdSize.sp28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: filled ? td.ac : null,
                borderRadius: BorderRadius.circular(TdSize.rTile),
                border: Border.all(
                  color: border,
                  width: TdSize.rHair,
                  strokeAlign: BorderSide.strokeAlignCenter,
                ),
              ),
              child: Text(
                '$score',
                style: todaySans(
                  size: TdSize.fsSm,
                  weight: TdWeight.fwBold,
                  color: filled ? td.onac : td.mut,
                ),
              ),
            ),
            Text(
              label,
              style: todaySans(
                size: TdSize.fsTiny,
                weight: selected ? TdWeight.fwBold : TdWeight.fwRegular,
                color: selected ? td.ink : td.mut,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The accent status chip the check-in card draws: a 19 px pill, or 17 px in
/// the check-in head.
class _CheckInChip extends StatelessWidget {
  const _CheckInChip({
    required this.label,
    this.icon,
    this.height = (TdSize.sp18 + TdSize.sp1),
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: height),
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp8),
        decoration: BoxDecoration(
          color: td.ac,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp4,
          children: [
            if (icon != null) Icon(icon, size: TdSize.sp11, color: td.onac),
            Text(
              label,
              style: todaySans(
                size: TdSize.fsXs,
                weight: TdWeight.fwBold,
                color: td.onac,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
