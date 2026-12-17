// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_check_in_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';

/// The check-in card: the Feel scale with its five states and the compact
/// dimmed row an old answer turns into.
class TodayCheckInCard extends StatelessWidget {
  const TodayCheckInCard({super.key, required this.controller});

  final CheckInController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final phase = controller.phase;
      if (phase == CheckInPhase.doneAndDimmed) {
        return TodayCheckInDone(
          score: controller.score,
          answeredAt: controller.answeredAt,
        );
      }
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
        SizedBox(
          height: (TdSize.sp18 + TdSize.sp1),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(TodayCheckInCopy.checkInCaption),
              TodayInkChip(
                label: TodayCheckInCopy.retry,
                onTap: controller.retryLoad,
              ),
            ],
          ),
        ),
        SizedBox(
          height: (TdSize.sp28 + TdSize.sp6),
          child: Row(
            spacing: TdSize.sp8,
            children: [
              Icon(TdIcons.cloudOff, size: TdSize.sp16, color: td.mut),
              Text(
                TodayCheckInCopy.loadFailed,
                style: todaySans(size: TdSize.fsSm, color: td.mut),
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
        SizedBox(
          height:
              phase == CheckInPhase.editAnswer ||
                  phase == CheckInPhase.saveFailed
              ? (TdSize.sp16 + TdSize.sp1)
              : TdSize.sp13,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(TodayCheckInCopy.checkInCaption),
              _HeadAction(phase: phase, controller: controller),
            ],
          ),
        ),
        SizedBox(
          height: (TdSize.sp40 + TdSize.sp3),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final choice in TodayCheckInCopy.scale)
                _Choice(
                  score: choice.$1,
                  label: choice.$2,
                  selected: score == choice.$1,
                  stored: controller.checkIn.value?.score == choice.$1,
                  phase: phase,
                  onTap: () => _tap(choice.$1, phase),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _tap(int value, CheckInPhase phase) {
    if (phase == CheckInPhase.editAnswer) {
      controller.selected.value = value;
      return;
    }
    if (phase == CheckInPhase.saving) return;
    if (phase == CheckInPhase.saveFailed) {
      controller.selected.value = value;
      controller.retry();
      return;
    }
    controller.answer(value);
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
      CheckInPhase.answered => Row(
        spacing: TdSize.sp8,
        children: [
          Text(
            answeredAt == null
                ? ''
                : '${TodayCheckInCopy.savedPrefix} ${TodayCheckInCopy.clock(answeredAt)}',
            style: todaySans(size: TdSize.fsXs, color: td.mut),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.beginEdit,
            child: Text(
              TodayCheckInCopy.edit,
              style: todaySans(
                size: TdSize.fsXs,
                weight: TdWeight.fwBold,
                color: td.acx,
              ),
            ),
          ),
        ],
      ),
      CheckInPhase.editAnswer => Row(
        spacing: TdSize.sp8,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.cancelEdit,
            child: Text(
              TodayCheckInCopy.cancel,
              style: todaySans(size: TdSize.fsXs, color: td.mut),
            ),
          ),
          _CheckInChip(
            label: TodayCheckInCopy.save,
            height: (TdSize.sp16 + TdSize.sp1),
            onTap: controller.save,
          ),
        ],
      ),
      CheckInPhase.saveFailed => Row(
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
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.wifiOff, size: TdSize.sp12, color: td.mut),
          Text(
            TodayCheckInCopy.sendsWhenOnline,
            style: todaySans(size: TdSize.fsXs, color: td.mut),
          ),
        ],
      ),
      CheckInPhase.doneAndDimmed => const SizedBox.shrink(),
      CheckInPhase.loadFailed => const SizedBox.shrink(),
    };
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.score,
    required this.label,
    required this.selected,
    required this.stored,
    required this.phase,
    required this.onTap,
  });

  final int score;
  final String label;
  final bool selected;
  final bool stored;
  final CheckInPhase phase;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final saving = phase == CheckInPhase.saving;
    final editing = phase == CheckInPhase.editAnswer;
    final filled = selected && phase != CheckInPhase.saving;
    final waiting = selected && saving;
    final previous = editing && stored && !selected;
    final border = filled
        ? td.ac
        : waiting
        ? td.acx
        : previous
        ? td.ink
        : td.dl;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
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

/// The compact check-in row an answer older than 90 minutes turns into.
class TodayCheckInDone extends StatelessWidget {
  /// The answered row's opacity in OpenPencil.
  static const double dimmedOpacity = 0.55;

  const TodayCheckInDone({
    super.key,
    required this.score,
    required this.answeredAt,
  });

  final int? score;
  final DateTime? answeredAt;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final value = score == null
        ? ''
        : '${TodayCheckInCopy.scaleLabel(score!)}'
              '${answeredAt == null ? '' : ' · ${TodayCheckInCopy.clock(answeredAt!)}'}';
    // OpenPencil dims the answered row to 55 %.
    return Opacity(
      opacity: dimmedOpacity,
      child: TodayCard(
        height: TdSize.sp18 + TdSize.sp20 + TdSize.sp1,
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp12,
          horizontal: TdSize.sp14,
        ),
        stretch: false,
        children: [
          Row(
            spacing: TdSize.sp8,
            children: [
              Icon(TdIcons.smile, size: TdSize.sp14, color: td.acx),
              const TodayCaption(TodayCheckInCopy.youFeltCaption),
              const Spacer(),
              Text(
                value,
                style: todaySans(
                  size: TdSize.fsSm,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
            ],
          ),
        ],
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: height,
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
