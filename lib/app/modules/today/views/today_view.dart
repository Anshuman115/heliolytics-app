// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_body_card.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_day_card.dart';
import 'package:heliolytics/app/modules/today/views/today_hero.dart';
import 'package:heliolytics/app/modules/today/views/today_loading.dart';
import 'package:heliolytics/app/modules/today/views/today_overlays.dart';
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
      final overlayOpen =
          state == TodayPageState.calendarSheet ||
          state == TodayPageState.bluetoothOff;
      return PopScope(
        canPop: !overlayOpen,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (state == TodayPageState.calendarSheet) {
            controller.closeCalendar();
          } else if (state == TodayPageState.bluetoothOff) {
            controller.dismissBluetoothPrompt();
          }
        },
        child: _page(context, state),
      );
    });
  }

  /// The rounded screen: the day under its top bar and nav, with the sheet or
  /// the dialog over it when one is open.
  Widget _page(BuildContext context, TodayPageState state) => ClipRRect(
    borderRadius: BorderRadius.circular(TdSize.rScreen),
    child: ColoredBox(
      color: context.td.bg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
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
          if (state == TodayPageState.calendarSheet) ...[
            const TodayScrim(),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: TodayCalendarSheet(controller: controller),
            ),
          ],
          if (state == TodayPageState.bluetoothOff) ...[
            const TodayScrim(),
            // Pen draws the dialog a little below the screen's centre.
            Padding(
              padding: const EdgeInsets.only(
                top: TdSize.sp26 + TdSize.sp1,
              ),
              child: Center(
                child: TodayBluetoothDialog(controller: controller),
              ),
            ),
          ],
        ],
      ),
    ),
  );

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
        status: controller.offline ? TodayCopy.offline : TodayCopy.dash,
        statusDotColor: controller.offline ? td.df : td.dim,
      ),
      // The sheet and the dialog take the screen: the bell steps aside.
      TodayPageState.calendarSheet ||
      TodayPageState.bluetoothOff => TdTopBar(
        kind: TopBarKind.tab,
        title: controller.title,
        status: TodayCopy.percent(controller.batteryPercent.value),
      ),
      TodayPageState.stale => TdTopBar(
        kind: TopBarKind.todayBell,
        title: controller.title,
        status: TodayCopy.daysAgo(controller.notSyncedDays ?? 0),
        statusDotColor: td.df,
      ),
      // A saved copy on screen says so where the battery would sit.
      _ => TdTopBar(
        kind: TopBarKind.todayBell,
        title: controller.title,
        status: controller.offline
            ? TodayCopy.offline
            : TodayCopy.percent(controller.batteryPercent.value),
        statusDotColor: controller.offline ? td.df : null,
      ),
    };
  }

  Widget _content(TodayPageState state) => switch (state) {
    TodayPageState.loading => TodayLoading(controller: controller),
    TodayPageState.failedToLoad => _failed(),
    TodayPageState.cloudApiNotSet => _cloudMismatch(),
    TodayPageState.noDataForDay => _noData(),
    TodayPageState.calendarSheet || TodayPageState.bluetoothOff => _underOverlay(),
    TodayPageState.stale => _stale(),
    TodayPageState.pastDaySelected => _standard(TodayHeroMode.pastDay),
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

  /// The stale day: a sync banner, the last saved day's cards in a quieter
  /// ink and no stress strip, which the day cannot support.
  Widget _stale() => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        TodayNoticeStrip(
          icon: TdIcons.refreshCw,
          title: TodayCopy.notSyncedDays(controller.notSyncedDays ?? 0),
          subtitle: TodayCopy.showing(controller.displayedShortDay),
          action: TodayCopy.sync,
          onAction: controller.syncNow,
        ),
        TodayHero(controller: controller, mode: TodayHeroMode.stale),
        TodaySleepLoad(controller: controller, dimmed: true),
        TodayBodyCard(controller: controller, stale: true),
        TodayDayCard(controller: controller, stale: true),
      ],
    ),
  );

  /// The page behind the calendar sheet and the Bluetooth dialog: the same
  /// cards without the entries the overlays cover.
  Widget _underOverlay() => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        TodayHero(controller: controller, showTag: false),
        TodaySleepLoad(controller: controller),
        TodayBodyCard(controller: controller),
        TodayDayCard(controller: controller, showEdit: false),
      ],
    ),
  );

  /// The saved days under the Cloud API strip, or the no-data layout when the
  /// phone has nothing saved. The strip's own data comes from the API, so its
  /// card is not drawn.
  Widget _cloudMismatch() => controller.hasDayData
      ? SingleChildScrollView(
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
        )
      : Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp6,
            children: [
              const TodayCloudStrip(),
              TodayHero(controller: controller, mode: TodayHeroMode.empty),
              TodaySyncCard(onSync: controller.syncNow),
              const TodayAfterSyncCard(),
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
