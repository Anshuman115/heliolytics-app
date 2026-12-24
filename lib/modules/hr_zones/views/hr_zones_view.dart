// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/hr_zones/controllers/hr_zones_controller.dart';
import 'package:heliolytics/modules/hr_zones/views/hr_zones_cards.dart';
import 'package:heliolytics/modules/hr_zones/views/hr_zones_copy.dart';
import 'package:heliolytics/modules/hr_zones/views/hr_zones_sheets.dart';

/// Workouts › Heart zones: the maximum heart rate, its source and the five
/// zone edges, with the edge sheet, max sheet, reset confirm and saved toast.
class HrZonesView extends GetView<HrZonesController> {
  const HrZonesView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Obx(() {
      final state = controller.pageState;
      final edgeZone = controller.editingZone.value;
      final maxOpen = controller.maxSheetOpen.value;
      final resetOpen = controller.resetConfirmOpen.value;
      final overlay = edgeZone != null || maxOpen || resetOpen;
      final saving = controller.saving.value;
      final VoidCallback? closeOverlay = saving
          ? null
          : edgeZone != null
          ? controller.closeEdgeSheet
          : maxOpen
          ? controller.closeMaxSheet
          : controller.cancelResetConfirm;
      final page = Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            TdScreen(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp10,
                children: [
                  const TdBackBar(title: HrZonesCopy.title),
                  if (state == HrZonesPageState.loading)
                    const _HrZonesLoading()
                  else if (state == HrZonesPageState.loadError)
                    _HrZonesLoadError(
                      onRetry: () => unawaited(controller.load()),
                    )
                  else
                    _loaded(context),
                ],
              ),
            ),
            if (overlay)
              Positioned.fill(
                child: ExcludeSemantics(
                  child: TdTap(
                    onTap: closeOverlay,
                    child: ColoredBox(
                      color: colors.ink.withValues(alpha: hrZonesScrimAlpha),
                    ),
                  ),
                ),
              ),
            if (edgeZone != null)
              Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                  top: false,
                  child: HrZonesEdgeSheet(
                    controller: controller,
                    zone: edgeZone,
                  ),
                ),
              ),
            if (maxOpen)
              Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                  top: false,
                  child: HrZonesMaxSheet(controller: controller),
                ),
              ),
            if (resetOpen)
              Center(child: HrZonesResetDialog(controller: controller)),
            if (controller.saved.value)
              Positioned(
                left: TdSize.sp16,
                right: TdSize.sp16,
                bottom: TdSize.sp32,
                child: _DismissesAfter(
                  onDismiss: controller.dismissSaved,
                  child: TdTap(
                    onTap: controller.dismissSaved,
                    child: TdToast(
                      icon: TdIcons.check,
                      iconColor: colors.acx,
                      label: HrZonesCopy.savedToast,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
      return TdSheetScope(open: overlay, onClose: closeOverlay, child: page);
    });
  }

  Widget _loaded(BuildContext context) {
    final loaded = controller.profile.value;
    if (loaded == null) return const _HrZonesLoading();
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        HrZonesHeroCard(
          profile: loaded,
          onSetMax: controller.openMaxSheet,
          onLearnAgain: () => unawaited(controller.learnAgain()),
          learning: controller.learning.value,
        ),
        // A failure with no sheet or dialog up is Learn it again's.
        if (controller.saveFailed.value &&
            controller.editingZone.value == null &&
            !controller.maxSheetOpen.value &&
            !controller.resetConfirmOpen.value)
          HrZonesSaveFailedBanner(
            message: controller.saveErrorMessage,
            onRetry: () => unawaited(controller.learnAgain()),
          ),
        HrZonesZonesCard(
          model: loaded.model,
          startsPct: loaded.zoneStartsPct,
          custom: controller.customZones,
          openZone: controller.editingZone.value,
          onZoneTap: controller.openEdgeSheet,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: TdSize.sp4),
          child: Row(
            spacing: TdSize.sp8,
            children: [
              Icon(TdIcons.info, size: 14, color: colors.mut),
              Expanded(
                child: Text(
                  HrZonesCopy.zoneNote,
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
        if (controller.customZones)
          TdButton(
            label: HrZonesCopy.backToUsualZones,
            icon: TdIcons.rotateCcw,
            kind: ButtonKind.secondary,
            onPressed: controller.openResetConfirm,
          ),
      ],
    );
  }
}

class _HrZonesLoading extends StatelessWidget {
  const _HrZonesLoading();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        const TdCard(
          padding: EdgeInsets.symmetric(
            vertical: TdSize.sp14,
            horizontal: TdSize.sp18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp8,
            children: [
              TdSkeleton(width: 100, height: 10),
              TdSkeleton(width: 150, height: 70),
              TdSkeleton(width: 200, height: 28, radius: TdSize.rTile),
            ],
          ),
        ),
        TdCard(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp12,
            horizontal: TdSize.sp18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: TdSkeleton(width: 60, height: 10),
              ),
              const TdSkeleton(height: 14, radius: TdSize.rPill),
              for (var i = 0; i < 5; i++)
                const SizedBox(
                  height: 34,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        spacing: TdSize.sp10,
                        children: [
                          TdSkeleton(
                            width: 6,
                            height: 34,
                            radius: TdSize.rBarLg,
                          ),
                          SizedBox(width: TdSize.sp5),
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: TdSize.sp5,
                            children: [
                              TdSkeleton(width: 60, height: 9),
                              TdSkeleton(width: 100, height: 13),
                            ],
                          ),
                        ],
                      ),
                      TdSkeleton(width: 60, height: 17),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HrZonesLoadError extends StatelessWidget {
  const _HrZonesLoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        TdCard(
          padding: const EdgeInsets.all(TdSize.sp20),
          child: Column(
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
                  child: Icon(TdIcons.cloudOff, size: 22, color: colors.onac),
                ),
              ),
              Text(
                HrZonesCopy.loadFailedTitle,
                style: TextStyle(
                  fontFamily: TdFont.fontHand,
                  fontSize: TdSize.fsHand,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 30 / TdSize.fsHand,
                ),
              ),
              Text(
                HrZonesCopy.loadFailedMessage,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
              TdButton(
                label: HrZonesCopy.tryAgain,
                icon: TdIcons.refreshCw,
                onPressed: onRetry,
              ),
            ],
          ),
        ),
        const TdCard(
          padding: EdgeInsets.symmetric(
            vertical: TdSize.sp16,
            horizontal: TdSize.sp18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp10,
            children: [
              TdSkeleton(width: 76, height: 10),
              TdSkeleton(width: 210, height: 22),
              TdSkeleton(width: 130, height: 10),
            ],
          ),
        ),
        const Align(
          alignment: Alignment.centerLeft,
          child: TdHandNote(HrZonesCopy.nothingToShow),
        ),
      ],
    );
  }
}

/// Hides the saved toast a few seconds after it shows.
class _DismissesAfter extends StatefulWidget {
  const _DismissesAfter({required this.onDismiss, required this.child});

  static const Duration delay = Duration(seconds: 4);

  final VoidCallback onDismiss;
  final Widget child;

  @override
  State<_DismissesAfter> createState() => _DismissesAfterState();
}

class _DismissesAfterState extends State<_DismissesAfter> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(_DismissesAfter.delay, widget.onDismiss);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
