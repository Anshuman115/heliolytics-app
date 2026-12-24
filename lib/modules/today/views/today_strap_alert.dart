// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/nudges.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/modules/today/controllers/strap_alert_controller.dart';
import 'package:heliolytics/modules/today/views/strap_alert_copy.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';

/// The icon a strap alert kind draws.
IconData strapAlertIcon(StrapAlertState state) => switch (state) {
  StrapAlertState.highHeartRate => TdIcons.heartPulse,
  StrapAlertState.lowBloodOxygen => TdIcons.droplet,
  StrapAlertState.highStress => TdIcons.activity,
  StrapAlertState.irregularRhythm => TdIcons.heartCrack,
  StrapAlertState.allAlertsSheet ||
  StrapAlertState.noneToday => TdIcons.shieldCheck,
};

/// Today › Strap alert: the day's newest strap alert under the hero, with the
/// rest behind the all alerts sheet.
///
/// OpenPencil draws no loading or failed frame for the row, so it draws nothing until
/// the day has loaded.
class StrapAlertCard extends StatelessWidget {
  const StrapAlertCard({super.key, required this.controller});

  /// The row's height in OpenPencil's frames.
  static const double height = 54;

  /// The 34 px icon tile.
  static const double _tile = 34;

  final StrapAlertController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Obx(() {
      if (controller.status.value != LoadStatus.ready ||
          !controller.served.value) {
        return const SizedBox.shrink();
      }
      final alert = controller.alert;
      final hasAlerts = alert != null;
      final state = hasAlerts
          ? StrapAlertController.stateForKind(alert.type) ??
                StrapAlertState.noneToday
          : StrapAlertState.noneToday;
      final card = Container(
        height: height,
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp10,
          horizontal: TdSize.sp12,
        ),
        decoration: BoxDecoration(
          color: td.card,
          borderRadius: BorderRadius.circular(TdSize.r22),
        ),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Container(
              width: _tile,
              height: _tile,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: hasAlerts ? td.ac : td.well,
                borderRadius: BorderRadius.circular(TdSize.rLg),
              ),
              child: Icon(
                strapAlertIcon(state),
                size: TdSize.sp18,
                color: hasAlerts ? td.onac : td.acx,
              ),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp1,
                children: [
                  Text(
                    hasAlerts
                        ? StrapAlertCopy.title(alert)
                        : StrapAlertCopy.noneTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: todaySans(
                      size: TdSize.fsLabel,
                      weight: TdWeight.fwBold,
                      color: td.ink,
                    ),
                  ),
                  Text(
                    hasAlerts
                        ? StrapAlertCopy.subtitle(alert)
                        : StrapAlertCopy.noneSubtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: todaySans(size: TdSize.fsXs, color: td.mut),
                  ),
                ],
              ),
            ),
            if (hasAlerts && controller.moreCount > 0)
              Container(
                height: TdSize.sp18 + TdSize.sp1,
                padding: const EdgeInsets.symmetric(horizontal: TdSize.sp7),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: td.well,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
                child: Text(
                  '+${controller.moreCount}',
                  style: todaySans(
                    size: TdSize.fsXs,
                    weight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
              ),
            if (hasAlerts)
              Icon(TdIcons.chevronRight, size: TdSize.sp16, color: td.mut),
          ],
        ),
      );
      if (!hasAlerts) return card;
      return TdTap(
        onTap: controller.openSheet,
        child: card,
      );
    });
  }
}

/// The all alerts sheet over the page: a scrim over the frame and the sheet at
/// its foot.
class StrapAlertSheetLayer extends StatelessWidget {
  const StrapAlertSheetLayer({
    super.key,
    required this.controller,
    this.onOpenAlert,
  });

  final StrapAlertController controller;

  /// A row's tap; null opens the row's metric in Trends.
  final void Function(Nudge alert)? onOpenAlert;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Obx(() {
      if (!controller.sheetOpen.value || !controller.hasAlerts) {
        return const SizedBox.shrink();
      }
      return Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onTap: controller.closeSheet,
              child: ColoredBox(color: td.ink.withValues(alpha: 0.45)),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: _AllAlertsSheet(
              controller: controller,
              onOpenAlert: onOpenAlert,
            ),
          ),
        ],
      );
    });
  }
}

class _AllAlertsSheet extends StatelessWidget {
  const _AllAlertsSheet({required this.controller, this.onOpenAlert});

  /// The sheet's height in OpenPencil's frame.
  static const double _height = 300;

  /// The head row's height.
  static const double _headHeight = 15;

  /// The Done button's width; Alert settings takes the rest.
  static const double _doneWidth = 96;

  final StrapAlertController controller;
  final void Function(Nudge alert)? onOpenAlert;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: _height,
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp22,
        TdSize.sp16,
        TdSize.sp22,
        TdSize.sp32 + TdSize.sp2,
      ),
      decoration: BoxDecoration(color: td.card),
      child: Column(
        spacing: TdSize.sp12,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(
            height: TdSize.sp4,
            child: Center(child: TdGrabHandle()),
          ),
          SizedBox(
            height: _headHeight,
            child: Row(
              children: [
                Text(
                  StrapAlertCopy.sheetCaption,
                  style: todaySans(
                    size: TdSize.fsCaption,
                    weight: TdWeight.fwMedium,
                    color: td.mut,
                    letterSpacing: TdSize.lsCaps,
                  ),
                ),
                const Spacer(),
                Icon(TdIcons.info, size: _headHeight, color: td.mut),
              ],
            ),
          ),
          Text(
            StrapAlertCopy.sheetTitle(controller.alertCount),
            style: todaySans(
              size: TdSize.fsH2,
              weight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final alert in controller.alerts)
                    _AlertRow(
                      alert: alert,
                      // A row that leads nowhere draws no chevron.
                      onTap: onOpenAlert == null && alert.link?.metric == null
                          ? null
                          : () => _open(alert),
                    ),
                ],
              ),
            ),
          ),
          Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(
                child: TdButton(
                  label: StrapAlertCopy.alertSettings,
                  icon: TdIcons.settings2,
                  kind: ButtonKind.secondary,
                  height: TdSize.sp40 + TdSize.sp4,
                  radius: TdSize.rXl,
                  onPressed: () {
                    controller.closeSheet();
                    Get.toNamed<void>(Routes.bandAlerts);
                  },
                ),
              ),
              SizedBox(
                width: _doneWidth,
                child: TdButton(
                  label: StrapAlertCopy.done,
                  height: TdSize.sp40 + TdSize.sp4,
                  radius: TdSize.rXl,
                  onPressed: controller.closeSheet,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _open(Nudge alert) {
    final callback = onOpenAlert;
    if (callback != null) {
      callback(alert);
      return;
    }
    final link = alert.link!;
    controller.closeSheet();
    Get.find<ShellNavController>().open(
      NavTab.trends,
      metric: link.metric,
      dayKey: link.dayKey ?? controller.dayKey,
      period: TrendPeriod.day,
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({required this.alert, required this.onTap});

  /// The row's height in OpenPencil's sheet.
  static const double _height = 53;

  /// The 30 px icon tile.
  static const double _tile = 30;

  final Nudge alert;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final state =
        StrapAlertController.stateForKind(alert.type) ??
        StrapAlertState.noneToday;
    return TdTap(
      onTap: onTap,
      child: SizedBox(
        height: _height,
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Container(
              width: _tile,
              height: _tile,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: td.well,
                borderRadius: BorderRadius.circular(TdSize.rMd),
              ),
              child: Icon(
                strapAlertIcon(state),
                size: TdSize.sp14 + TdSize.sp1,
                color: td.acx,
              ),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp1,
                children: [
                  Text(
                    StrapAlertCopy.title(alert),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: todaySans(
                      size: TdSize.fsLabelPlus,
                      weight: TdWeight.fwSemibold,
                      color: td.ink,
                    ),
                  ),
                  Text(
                    StrapAlertCopy.sheetSubtitle(alert),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: todaySans(size: TdSize.fsXs, color: td.mut),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(
                TdIcons.chevronRight,
                size: TdSize.sp14 + TdSize.sp1,
                color: td.mut,
              ),
          ],
        ),
      ),
    );
  }
}
