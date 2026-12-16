// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_screen.dart';
import 'package:heliolytics/app/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/app/modules/strap/views/strap_battery_hero.dart';
import 'package:heliolytics/app/modules/strap/views/strap_controls.dart';
import 'package:heliolytics/app/modules/strap/views/strap_header.dart';
import 'package:heliolytics/app/modules/strap/views/strap_spo2_card.dart';

/// Strap: the link, the battery, sync and the SpO2 settings.
class StrapView extends GetView<StrapController> {
  const StrapView({super.key});

  /// OpenPencil drops the fine print on the frames that carry a banner.
  static const Set<StrapPageState> _bannerStates = {
    StrapPageState.disconnected,
    StrapPageState.syncError,
    StrapPageState.keyRequired,
    StrapPageState.statusUnavailable,
    StrapPageState.linkDropped,
    StrapPageState.uploadWaiting,
    StrapPageState.syncInterrupted,
    StrapPageState.syncFailed,
    StrapPageState.settingsFailed,
    StrapPageState.strapBusy,
  };

  /// The states OpenPencil draws in the off-day tone.
  static const Set<StrapPageState> _offTone = {
    StrapPageState.disconnected,
    StrapPageState.syncError,
    StrapPageState.keyRequired,
    StrapPageState.linkDropped,
    StrapPageState.uploadWaiting,
    StrapPageState.syncInterrupted,
    StrapPageState.syncFailed,
    StrapPageState.settingsFailed,
    StrapPageState.strapBusy,
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final notice = StrapNotice.of(controller);
      final toast = StrapUploadToast.of(controller);
      final kindsHero = controller.kindsHero;
      return DayTone(
        state: _offTone.contains(state) ? TdDayState.off : TdDayState.on,
        child: TdScreen(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  // Always drawn: after a sync the page stays in the kinds
                  // view, and hiding the entries left every strap setting
                  // unreachable until restart.
                  StrapEntryChips(controller: controller),
                ],
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp12,
                children: [
                  StrapFooterNote(controller: controller),
                  if (!_bannerStates.contains(state) && !kindsHero)
                    const StrapFinePrint(),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }
}
