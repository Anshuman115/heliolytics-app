// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_banner.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/app/modules/strap/views/strap_battery_hero.dart';
import 'package:heliolytics/app/modules/strap/views/strap_controls.dart';
import 'package:heliolytics/app/modules/strap/views/strap_copy.dart';
import 'package:heliolytics/app/modules/strap/views/strap_header.dart';
import 'package:heliolytics/app/modules/strap/views/strap_spo2_card.dart';

/// Strap: the link, the battery, sync and the SpO2 settings.
class StrapView extends GetView<StrapController> {
  const StrapView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Obx(() {
      final state = controller.state;
      final disconnected = state == StrapPageState.disconnected;
      return ClipRRect(
        borderRadius: BorderRadius.circular(TdSize.rScreen),
        child: ColoredBox(
          color: colors.bg,
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    TdSize.sp16,
                    TdSize.sp18,
                    TdSize.sp16,
                    TdSize.sp16,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: TdSize.sp12,
                        children: [
                          const StrapHeader(),
                          if (disconnected)
                            TdBanner(
                              icon: TdIcons.bluetooth,
                              title: StrapCopy.strapDisconnected,
                              subtitle: StrapCopy.outOfRange,
                              actionLabel: StrapCopy.retry,
                              onAction: controller.syncNow,
                            ),
                          StrapBatteryHero(controller: controller),
                          StrapPrimaryControl(controller: controller),
                          StrapActionRow(controller: controller),
                          StrapSpo2Card(controller: controller),
                          StrapSecondaryRow(controller: controller),
                          StrapEntryChips(controller: controller),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: TdSize.sp12,
                        children: [
                          StrapFooterNote(controller: controller),
                          if (!disconnected) const StrapFinePrint(),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}
