// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/max_hr_source_copy.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/hr_zones/controllers/hr_zones_controller.dart';
import 'package:heliolytics/modules/hr_zones/views/hr_zones_copy.dart';

/// The edge sheet: edits the selected zone's start and end edges.
class HrZonesEdgeSheet extends StatelessWidget {
  const HrZonesEdgeSheet({
    super.key,
    required this.controller,
    required this.zone,
  });

  final HrZonesController controller;
  final int zone;

  @override
  Widget build(BuildContext context) {
    return TdSheetContent(
      open: () => controller.draftStartBpm != null,
      builder: (context) {
        final start = controller.draftStartBpm!;
        final end = controller.draftEndBpm;
        final saving = controller.saving.value;
        final failed = controller.saveFailed.value;
        return _SheetFrame(
          children: [
            _SheetHead(
              caption: HrZonesCopy.zoneSheetCaption(zone),
              onClose: saving ? null : controller.closeEdgeSheet,
            ),
            Text(
              HrZonesCopy.moveItsEdges,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsH2,
                fontWeight: TdWeight.fwBold,
                color: context.td.ink,
                height: 33 / TdSize.fsH2,
              ),
            ),
            if (failed)
              HrZonesSaveFailedBanner(
                message: controller.saveErrorMessage,
                onRetry: () => unawaited(controller.retrySave()),
              ),
            _StepRow(
              label: HrZonesCopy.startsAt,
              subtitle: zone > 1
                  ? HrZonesCopy.zoneBelowEndsAt(zone, start)
                  : null,
              value: start,
              onMinus: controller.canStepStartsAt(-1)
                  ? () => controller.stepStartsAt(-1)
                  : null,
              onPlus: controller.canStepStartsAt(1)
                  ? () => controller.stepStartsAt(1)
                  : null,
            ),
            if (end != null)
              _StepRow(
                label: HrZonesCopy.endsAt,
                subtitle: HrZonesCopy.zoneAboveStartsAt(zone, end),
                value: end,
                onMinus: controller.canStepEndsAt(-1)
                    ? () => controller.stepEndsAt(-1)
                    : null,
                onPlus: controller.canStepEndsAt(1)
                    ? () => controller.stepEndsAt(1)
                    : null,
              ),
            Row(
              children: [
                TdPill(
                  label: HrZonesCopy.backToUsualZones,
                  icon: TdIcons.rotateCcw,
                  tone: PillTone.well,
                  onTap: saving ? null : controller.resetDraftToUsual,
                ),
              ],
            ),
            Row(
              spacing: TdSize.sp10,
              children: [
                Expanded(
                  child: TdButton(
                    label: HrZonesCopy.cancel,
                    kind: ButtonKind.secondary,
                    height: 44,
                    radius: TdSize.rXl,
                    onPressed: saving ? null : controller.closeEdgeSheet,
                  ),
                ),
                Expanded(
                  child: TdButton(
                    label: saving
                        ? HrZonesCopy.saving
                        : (failed ? HrZonesCopy.saveAgain : HrZonesCopy.save),
                    icon: saving
                        ? TdIcons.loader
                        : (failed ? TdIcons.refreshCw : null),
                    height: 44,
                    radius: TdSize.rXl,
                    onPressed: saving
                        ? null
                        : () => unawaited(controller.saveEdgeDraft()),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// The max heart rate sheet: steps a manual maximum from 120 to 230 bpm.
class HrZonesMaxSheet extends StatelessWidget {
  const HrZonesMaxSheet({super.key, required this.controller});

  final HrZonesController controller;

  @override
  Widget build(BuildContext context) {
    return TdSheetContent(
      open: () => controller.maxSheetOpen.value,
      builder: (context) {
        final colors = context.td;
        final max = controller.maxDraft.value;
        final saving = controller.saving.value;
        final failed = controller.saveFailed.value;
        return _SheetFrame(
          children: [
            _SheetHead(
              caption: HrZonesCopy.maxHrCaption,
              onClose: saving ? null : controller.closeMaxSheet,
            ),
            Text(
              HrZonesCopy.maxSheetTitle,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsH2,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 33 / TdSize.fsH2,
              ),
            ),
            Text(
              HrZonesCopy.maxSheetSubtitle,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 17 / TdSize.fsLabel,
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: TdSize.sp16,
                children: [
                  TdStepper(
                    icon: TdIcons.minus,
                    onTap: controller.canStepMaxDown
                        ? () => controller.stepMax(-1)
                        : null,
                    size: 48,
                    iconSize: 22,
                  ),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        spacing: TdSize.sp4,
                        children: [
                          Text(
                            '$max',
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsDisplaySm,
                              fontWeight: TdWeight.fwBold,
                              letterSpacing: -2,
                              color: colors.ink,
                              height: 1,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: TdSize.sp8),
                            child: Text(
                              HrZonesCopy.bpm,
                              style: TextStyle(
                                fontFamily: TdFont.fontSans,
                                fontSize: TdSize.fsSm,
                                fontWeight: TdWeight.fwRegular,
                                color: colors.mut,
                                height: 15 / TdSize.fsSm,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  TdStepper(
                    icon: TdIcons.plus,
                    onTap: controller.canStepMaxUp
                        ? () => controller.stepMax(1)
                        : null,
                    size: 48,
                    iconSize: 22,
                  ),
                ],
              ),
            ),
            const Center(
              child: TdPill(
                label: MaxHrSourceCopy.setByYou,
                icon: TdIcons.user,
                tone: PillTone.accent,
              ),
            ),
            if (failed)
              HrZonesSaveFailedBanner(
                message: controller.saveErrorMessage,
                onRetry: () => unawaited(controller.retrySave()),
              ),
            Row(
              spacing: TdSize.sp10,
              children: [
                Expanded(
                  child: TdButton(
                    label: HrZonesCopy.cancel,
                    kind: ButtonKind.secondary,
                    height: 44,
                    radius: TdSize.rXl,
                    onPressed: saving ? null : controller.closeMaxSheet,
                  ),
                ),
                Expanded(
                  child: TdButton(
                    label: saving
                        ? HrZonesCopy.saving
                        : (failed ? HrZonesCopy.saveAgain : HrZonesCopy.save),
                    icon: saving
                        ? TdIcons.loader
                        : (failed ? TdIcons.refreshCw : null),
                    height: 44,
                    radius: TdSize.rXl,
                    onPressed: saving
                        ? null
                        : () => unawaited(controller.saveMaxDraft()),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// The reset confirm dialog over a custom page.
class HrZonesResetDialog extends StatelessWidget {
  const HrZonesResetDialog({super.key, required this.controller});

  final HrZonesController controller;

  @override
  Widget build(BuildContext context) {
    return TdSheetContent(
      open: () => controller.resetConfirmOpen.value,
      builder: (context) {
        final colors = context.td;
        final saving = controller.saving.value;
        final failed = controller.saveFailed.value;
        return Container(
          width: 296,
          padding: const EdgeInsets.all(TdSize.sp20),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(TdSize.rCard),
          ),
          child: SingleChildScrollView(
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
                      borderRadius: BorderRadius.circular(TdSize.rTile),
                    ),
                    child: Icon(
                      TdIcons.rotateCcw,
                      size: 22,
                      color: colors.onac,
                    ),
                  ),
                ),
                Text(
                  HrZonesCopy.resetTitle,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsH3,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 28 / TdSize.fsH3,
                  ),
                ),
                Text(
                  failed ? controller.saveErrorMessage : HrZonesCopy.resetBody,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwRegular,
                    color: failed ? colors.acx : colors.mut,
                    height: 17 / TdSize.fsLabel,
                  ),
                ),
                _InkButton(
                  label: HrZonesCopy.reset,
                  icon: TdIcons.rotateCcw,
                  height: 46,
                  onTap: saving
                      ? null
                      : () => unawaited(controller.confirmReset()),
                ),
                TdButton(
                  label: HrZonesCopy.keepMine,
                  kind: ButtonKind.secondary,
                  height: 46,
                  radius: TdSize.rXl,
                  onPressed: saving ? null : controller.cancelResetConfirm,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The "Couldn't save" banner inside a sheet, with the server message and
/// Retry.
class HrZonesSaveFailedBanner extends StatelessWidget {
  const HrZonesSaveFailedBanner({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp12,
      ),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.ac,
              borderRadius: BorderRadius.circular(TdSize.r15),
            ),
            child: Icon(TdIcons.cloudOff, size: 22, color: colors.onac),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp1,
              children: [
                Text(
                  HrZonesCopy.saveFailedTitle,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                Text(
                  message,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 15 / TdSize.fsCaption,
                  ),
                ),
              ],
            ),
          ),
          TdTap(
            onTap: onRetry,
            child: Container(
              padding: const EdgeInsets.symmetric(
                vertical: TdSize.sp8,
                horizontal: TdSize.sp12,
              ),
              decoration: BoxDecoration(
                color: colors.ink,
                borderRadius: BorderRadius.circular(TdSize.rPill),
              ),
              child: Text(
                HrZonesCopy.retry,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwBold,
                  color: colors.bg,
                  height: 15 / TdSize.fsSm,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp22,
          TdSize.sp16,
          TdSize.sp22,
          TdSize.sp18,
        ),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(TdSize.rCard),
          ),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: children,
          ),
        ),
      ),
    );
  }
}

class _SheetHead extends StatelessWidget {
  const _SheetHead({required this.caption, required this.onClose});

  final String caption;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 16),
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Expanded(
            child: Text(
              caption,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwMedium,
                letterSpacing: TdSize.lsCaps,
                color: colors.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
          ),
          TdTap(
            label: HrZonesCopy.close,
            onTap: onClose,
            child: Icon(TdIcons.x, size: 16, color: colors.mut),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final String? subtitle;
  final int value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp6),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBodyLg,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      height: 19 / TdSize.fsBodyLg,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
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
            SizedBox(
              width: 144,
              child: Row(
                spacing: TdSize.sp8,
                children: [
                  TdStepper(
                    icon: TdIcons.minus,
                    onTap: onMinus,
                    size: 36,
                    iconSize: 16,
                  ),
                  SizedBox(
                    width: 56,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '$value',
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsNum28,
                          fontWeight: TdWeight.fwBold,
                          letterSpacing: -0.5,
                          color: colors.ink,
                          height: 34 / TdSize.fsNum28,
                        ),
                      ),
                    ),
                  ),
                  TdStepper(
                    icon: TdIcons.plus,
                    onTap: onPlus,
                    size: 36,
                    iconSize: 16,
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

class _InkButton extends StatelessWidget {
  const _InkButton({
    required this.label,
    required this.icon,
    required this.height,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: colors.ink,
          borderRadius: BorderRadius.circular(TdSize.rXl),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: TdSize.sp8,
          children: [
            Icon(icon, size: 18, color: colors.bg),
            Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitleSm,
                fontWeight: TdWeight.fwBold,
                color: colors.bg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
