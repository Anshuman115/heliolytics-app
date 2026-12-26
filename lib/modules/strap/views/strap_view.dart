// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/modules/strap/views/strap_battery_hero.dart';
import 'package:heliolytics/modules/strap/views/strap_controls.dart';
import 'package:heliolytics/modules/strap/views/strap_header.dart';
import 'package:heliolytics/modules/strap/views/strap_settings_cards.dart';
import 'package:heliolytics/modules/strap/views/strap_spo2_card.dart';

/// Strap: the link, the battery, sync and the SpO2 settings.
class StrapView extends StatefulWidget {
  const StrapView({super.key});

  @override
  State<StrapView> createState() => _StrapViewState();
}

class _StrapViewState extends State<StrapView> with WidgetsBindingObserver {
  /// How often the relative sync time is read again while the page is open.
  static const Duration _tick = Duration(minutes: 1);

  /// The states OpenPencil draws in the off-day tone.
  static const Set<StrapPageState> _offTone = {
    StrapPageState.disconnected,
    StrapPageState.bluetoothOff,
    StrapPageState.permissionMissing,
    StrapPageState.syncError,
    StrapPageState.keyRequired,
    StrapPageState.linkDropped,
    StrapPageState.uploadWaiting,
    StrapPageState.signedOut,
    StrapPageState.syncInterrupted,
    StrapPageState.syncFailed,
    StrapPageState.settingsFailed,
    StrapPageState.strapBusy,
  };

  Timer? _timer;

  StrapController get controller => Get.find<StrapController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(_tick, (_) => controller.tick());
    // A Find failure is shown once; coming back to the page starts clean.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => controller.clearFindFailure(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// A timer can stall while the app sleeps, so coming back reads the clock
  /// again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) controller.resumed();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final controller = this.controller;
      final state = controller.state;
      final notice = StrapNotice.of(controller);
      final toast = StrapUploadToast.of(controller);
      final kindsHero = controller.kindsHero;
      final spo2 = StrapSpo2Card(
        controller: controller,
        locked: controller.settingsLocked,
        lowAlertChoices: controller.lowAlertChoices,
      );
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
                  ?notice,
                  for (final setting in controller.readingsOff)
                    StrapReadingOffCard(
                      key: ValueKey(setting),
                      controller: controller,
                      setting: setting,
                    ),
                  StrapBatteryHero(controller: controller),
                  StrapPrimaryControl(controller: controller),
                  StrapActionRow(controller: controller),
                  if (state == StrapPageState.spo2Loading)
                    TdLoading(child: spo2)
                  else
                    spo2,
                  if (toast != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 35),
                      child: Center(heightFactor: 1, child: toast),
                    ),
                  StrapSecondaryRow(controller: controller),
                  // Always drawn: after a sync the page stays in the kinds
                  // view, and hiding the entries left every strap setting
                  // unreachable until restart.
                  StrapEntryChips(controller: controller),
                  StrapSettingRows(controller: controller),
                ],
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp12,
                children: [
                  StrapFooterNote(controller: controller),
                  if (notice == null && !kindsHero) const StrapFinePrint(),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }
}
