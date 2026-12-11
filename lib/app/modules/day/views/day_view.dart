// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/day/controllers/day_controller.dart';
import 'package:heliolytics/app/modules/day/views/day_copy.dart';
import 'package:heliolytics/app/modules/day/views/day_error_content.dart';
import 'package:heliolytics/app/modules/day/views/day_loaded_content.dart';
import 'package:heliolytics/app/modules/day/views/day_loading_content.dart';
import 'package:heliolytics/app/modules/day/views/day_strain_sheet.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';

/// Day details › Day: the load hero, the day's signals and activities, the
/// weekly load, and the strain sheet over the loaded page.
class DayView extends GetView<DayController> {
  const DayView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final colors = context.td;
      final open = controller.strainSheetOpen.value;
      return Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(TdSize.rScreen),
            child: ColoredBox(
              color: colors.bg,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  TdSize.sp16,
                  TdSize.sp18,
                  TdSize.sp16,
                  TdSize.sp16,
                ),
                child: Column(
                  spacing: TdSize.sp10,
                  children: [
                    TdTopBar(
                      kind: TopBarKind.dayStart,
                      title: controller.title,
                      status: _statusText(controller),
                      statusMuted:
                          controller.statusKind == DayStatusKind.syncing,
                      statusDotColor: switch (controller.pageState) {
                        DayPageState.loading => colors.dim,
                        DayPageState.error => colors.ac,
                        _ => null,
                      },
                    ),
                    Expanded(child: _content(controller)),
                    TdNav(
                      active: NavTab.today,
                      onTap: (tab) =>
                          Get.find<ShellNavController>().open(tab),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (open) ...[
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: controller.closeStrainSheet,
                child: ColoredBox(color: colors.ink.withValues(alpha: 0.45)),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: DayStrainSheet(onClose: controller.closeStrainSheet),
            ),
          ],
        ],
      );
    });
  }

  static Widget _content(DayController controller) {
    return switch (controller.pageState) {
      DayPageState.loading => const DayLoadingContent(),
      DayPageState.error => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Expanded(child: DayErrorContent(controller: controller)),
          const TdHandNote(DayCopy.offlineNote),
        ],
      ),
      DayPageState.needsProfile ||
      DayPageState.noActivities ||
      DayPageState.noTrend ||
      DayPageState.hrMissing ||
      DayPageState.loaded ||
      DayPageState.pastDay => DayLoadedContent(controller: controller),
    };
  }

  static String _statusText(DayController controller) {
    return switch (controller.statusKind) {
      DayStatusKind.syncing => 'syncing',
      DayStatusKind.offline => 'offline',
      DayStatusKind.saved => 'saved',
      DayStatusKind.battery => switch (controller.batteryPercent.value) {
        final battery? => '$battery%',
        null => '—',
      },
    };
  }
}
