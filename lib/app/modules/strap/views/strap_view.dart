// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/app/modules/strap/views/strap_battery_hero.dart';
import 'package:heliolytics/app/modules/strap/views/strap_controls.dart';
import 'package:heliolytics/app/modules/strap/views/strap_header.dart';
import 'package:heliolytics/app/modules/strap/views/strap_spo2_card.dart';

/// Strap: the link, the battery, sync and the SpO2 settings.
class StrapView extends GetView<StrapController> {
  const StrapView({super.key});

  /// Pen drops the fine print on the frames that carry a banner.
  static const Set<StrapPageState> _bannerStates = {
    StrapPageState.disconnected,
    StrapPageState.syncError,
    StrapPageState.keyRequired,
    StrapPageState.statusUnavailable,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Obx(() {
      final state = controller.state;
      final notice = StrapNotice.of(controller);
      final toast = StrapUploadToast.of(controller);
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
                          if (notice != null) notice,
                          StrapBatteryHero(controller: controller),
                          StrapPrimaryControl(controller: controller),
                          StrapActionRow(controller: controller),
                          StrapSpo2Card(controller: controller),
                          if (toast != null)
                            SizedBox(height: 35, child: Center(child: toast)),
                          StrapSecondaryRow(controller: controller),
                          StrapEntryChips(controller: controller),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: TdSize.sp12,
                        children: [
                          StrapFooterNote(controller: controller),
                          if (!_bannerStates.contains(state))
                            const StrapFinePrint(),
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
