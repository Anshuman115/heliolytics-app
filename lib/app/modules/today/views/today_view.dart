// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_body_card.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_day_card.dart';
import 'package:heliolytics/app/modules/today/views/today_hero.dart';
import 'package:heliolytics/app/modules/today/views/today_loading.dart';
import 'package:heliolytics/app/modules/today/views/today_sleep_load.dart';
import 'package:heliolytics/app/modules/today/views/today_stress_card.dart';

/// Today: the morning's readiness and vitals, last night's sleep, the week's
/// load, the day's stress and activities, plus the strap's battery.
class TodayView extends GetView<TodayController> {
  const TodayView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      return ClipRRect(
        borderRadius: BorderRadius.circular(TdSize.rScreen),
        child: ColoredBox(
          color: context.td.bg,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp16,
              TdSize.sp18,
              TdSize.sp16,
              TdSize.sp16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                _topBar(state),
                Expanded(
                  child: state == TodayPageState.loading
                      ? TodayLoading(controller: controller)
                      : _loaded(),
                ),
                const TdNav(active: NavTab.today),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _topBar(TodayPageState state) {
    if (state == TodayPageState.loading) {
      return TdTopBar(
        kind: TopBarKind.todayBellEdit,
        title: controller.title,
        status: TodayCopy.ellipsis,
        statusMuted: true,
      );
    }
    return TdTopBar(
      kind: TopBarKind.todayBell,
      title: controller.title,
      status: TodayCopy.percent(controller.batteryPercent.value),
    );
  }

  Widget _loaded() => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        TodayHero(controller: controller),
        TodaySleepLoad(controller: controller),
        TodayBodyCard(controller: controller),
        TodayStressCard(controller: controller),
        TodayDayCard(controller: controller),
      ],
    ),
  );
}
