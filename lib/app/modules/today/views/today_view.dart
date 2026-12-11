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
import 'package:heliolytics/app/modules/today/views/today_state_cards.dart';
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
                _topBar(context, state),
                Expanded(child: _content(state)),
                const TdNav(active: NavTab.today),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _topBar(BuildContext context, TodayPageState state) {
    final td = context.td;
    return switch (state) {
      TodayPageState.loading => TdTopBar(
        kind: TopBarKind.todayBellEdit,
        title: controller.title,
        status: TodayCopy.ellipsis,
        statusMuted: true,
      ),
      TodayPageState.failedToLoad => TdTopBar(
        kind: TopBarKind.todayEdit,
        title: controller.title,
        status: TodayCopy.offline,
        statusDotColor: td.df,
      ),
      TodayPageState.noDataForDay => TdTopBar(
        kind: TopBarKind.todayBellEdit,
        title: controller.title,
        status: TodayCopy.dash,
        statusDotColor: td.dim,
      ),
      _ => TdTopBar(
        kind: TopBarKind.todayBell,
        title: controller.title,
        status: TodayCopy.percent(controller.batteryPercent.value),
      ),
    };
  }

  Widget _content(TodayPageState state) => switch (state) {
    TodayPageState.loading => TodayLoading(controller: controller),
    TodayPageState.failedToLoad => _failed(),
    TodayPageState.cloudApiNotSet => _cloudMismatch(),
    TodayPageState.noDataForDay => _noData(),
    TodayPageState.baselineLearning => _standard(TodayHeroMode.learning),
    TodayPageState.noReadinessScore => _standard(TodayHeroMode.noScore),
    _ => _standard(TodayHeroMode.score),
  };

  /// The loaded day: hero, sleep and load, body, stress and the day's
  /// activities.
  Widget _standard(TodayHeroMode hero) => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        TodayHero(controller: controller, mode: hero),
        TodaySleepLoad(controller: controller),
        TodayBodyCard(controller: controller),
        TodayStressCard(controller: controller),
        TodayDayCard(controller: controller),
      ],
    ),
  );

  /// The same page under the Cloud API strip. The strip's own data comes from
  /// the API, so its card is not drawn.
  Widget _cloudMismatch() => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        const TodayCloudStrip(),
        TodayHero(controller: controller),
        TodaySleepLoad(controller: controller),
        TodayBodyCard(controller: controller),
        TodayDayCard(controller: controller),
      ],
    ),
  );

  /// The failed day: the error card over the last good day and its empty grid.
  Widget _failed() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        TodayErrorCard(onRetry: controller.load),
        TodayWaitingCard(
          waitingDays: controller.notSyncedDays,
          lastGoodDay: controller.newestSavedShortDay,
        ),
      ],
    ),
  );

  /// The empty day: the recovery skeleton over the sync card and what a sync
  /// would fill.
  Widget _noData() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        TodayHero(controller: controller, mode: TodayHeroMode.empty),
        TodaySyncCard(onSync: controller.syncNow),
        const TodayAfterSyncCard(),
      ],
    ),
  );
}
