// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/edit_workout_request.dart';
import 'package:heliolytics/modules/live_glance/views/live_glance_capsule.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/bluetooth_off_copy.dart';
import 'package:heliolytics/core/widgets/bluetooth_off_dialog.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/today_layout.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/modules/journal/controllers/journal_day_controller.dart';
import 'package:heliolytics/modules/journal/views/journal_today_row.dart';
import 'package:heliolytics/modules/live_glance/views/live_glance_hero.dart';
import 'package:heliolytics/modules/live_glance/views/live_glance_visibility.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/modules/today/controllers/today_briefs_controller.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_body_card.dart';
import 'package:heliolytics/modules/today/views/today_brief_card.dart';
import 'package:heliolytics/modules/today/views/today_check_in_card.dart';
import 'package:heliolytics/modules/today/views/today_copy.dart';
import 'package:heliolytics/modules/today/views/today_day_card.dart';
import 'package:heliolytics/modules/today/views/today_evening.dart';
import 'package:heliolytics/modules/today/views/today_hero.dart';
import 'package:heliolytics/modules/today/views/today_loading.dart';
import 'package:heliolytics/modules/today/views/today_overlays.dart';
import 'package:heliolytics/modules/today/views/today_partial_day.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';
import 'package:heliolytics/modules/today/views/today_sleep_steps.dart';
import 'package:heliolytics/modules/today/views/today_state_cards.dart';
import 'package:heliolytics/modules/today/views/today_stress_card.dart';
import 'package:heliolytics/modules/today/views/today_stuck_sync.dart';
import 'package:heliolytics/modules/today/views/your_week_card.dart';

/// Today: the morning's readiness and vitals, last night's sleep, the week's
/// load, the day's stress and activities, plus the strap's battery.
class TodayView extends GetView<TodayController> {
  const TodayView({
    super.key,
    this.tag,
    this.onOpenActivity,
    this.onOpenAsk,
    this.onEdit,
    this.onShowCards,
    this.editing = false,
    this.footer,
  });

  /// The shell's home tab keeps its controller under a tag; null finds the
  /// untagged route controller.
  @override
  final String? tag;

  /// The shell's way into the activity tab, drawn on the empty day card.
  final VoidCallback? onOpenActivity;

  /// Opens the Ask tab from a brief; null keeps the briefs inert.
  final VoidCallback? onOpenAsk;

  /// Opens Today edit from the top bar and the day card.
  final VoidCallback? onEdit;

  /// The edit page opens its sheet instead of only clearing storage.
  final VoidCallback? onShowCards;

  /// Draws the page behind the edit sheet: the plain top bar and no Edit
  /// entries of its own.
  final bool editing;

  /// Extra content after the cards, e.g. the edit sheet's standalone Edit
  /// row.
  final Widget? footer;

  /// The strap's battery page, opened from the low battery notice.
  void _openStrap() => Get.toNamed<void>(Routes.strap);

  /// Start workout: pick a sport for a new workout.
  void _openSportChooser() => Get.toNamed<void>(Routes.workoutSportChooser);

  /// Tonight's plan and its wind-down reminder.
  void _openSleepPlan() => Get.toNamed<void>(Routes.sleepPlan);

  /// The recovery page for the day on screen.
  void _openRecovery() =>
      Get.toNamed<void>(Routes.recovery(controller.displayedDayKey));

  /// The body page for the day on screen.
  void _openBody() =>
      Get.toNamed<void>(Routes.body(controller.displayedDayKey));

  /// All metrics for the day on screen.
  void _openAllMetrics() =>
      Get.toNamed<void>(Routes.allMetricsFor(controller.displayedDayKey));

  /// The stress page for the day on screen.
  void _openStress() =>
      Get.toNamed<void>(Routes.stress(controller.displayedDayKey));

  /// The night page for the day on screen.
  void _openNight() =>
      Get.toNamed<void>(Routes.night(controller.displayedDayKey));

  /// The sleep half of the sleep and load row: the deleted-sleep list when the
  /// night was deleted (the way the night page offers it), else the night.
  void _openSleep() => controller.sleepDeleted
      ? Get.toNamed<void>(Routes.sleepDeleted)
      : _openNight();

  /// The steps page for the day on screen, the one All metrics opens.
  void _openSteps() =>
      Get.toNamed<void>(Routes.steps(controller.displayedDayKey));

  /// The summary of the tapped [activity].
  void _openWorkout(ActivityMetric activity) {
    final id = activity.id;
    if (id != null) Get.toNamed<void>(Routes.workoutSummary(id));
  }

  /// Add on an empty day: today starts a workout, a past day adds one to
  /// that day.
  VoidCallback? get _addActivity {
    final openActivity = onOpenActivity;
    if (openActivity == null || controller.isTodaySelected) {
      return openActivity;
    }
    return () => Get.toNamed<void>(
      Routes.editWorkout,
      arguments: EditWorkoutRequest.add(
        dayKey: controller.displayedDayKey,
        sportId: 'free_training',
      ),
    );
  }

  /// Any card's Retry reads every failed part of the page again.
  void _retryFailed() {
    unawaited(controller.retryFailed());
    if (controller.showsCheckIn && Get.isRegistered<CheckInController>()) {
      Get.find<CheckInController>().retryLoad();
    }
  }

  /// Wraps [child] so a tap opens its page.
  Widget _opens(Widget child, VoidCallback onTap) => TdTap(
    onTap: onTap,
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final partialSheet = controller.partialDaySheetOpen.value;
      final overlayOpen =
          state == TodayPageState.calendarSheet ||
          state == TodayPageState.bluetoothOff ||
          partialSheet;
      return PopScope(
        canPop: !overlayOpen,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (state == TodayPageState.calendarSheet) {
            controller.closeCalendar();
          } else if (state == TodayPageState.bluetoothOff) {
            controller.dismissBluetoothPrompt();
          } else if (partialSheet) {
            controller.closePartialDaySheet();
          }
        },
        child: _page(context, state),
      );
    });
  }

  /// The rounded screen: the day under its top bar and nav, with the sheet or
  /// the dialog over it when one is open.
  Widget _page(BuildContext context, TodayPageState state) {
    final edge = switch (state) {
      TodayPageState.offline || TodayPageState.batteryLow => state,
      _ => null,
    };
    final base = edge == null ? state : controller.baseState;
    // The edge frames space the cards a little further apart under the
    // notice than the morning page does.
    final gap = edge == null ? TdSize.sp6 : TdSize.sp8;
    return _screen(context, state, base, edge, gap);
  }

  Widget _screen(
    BuildContext context,
    TodayPageState state,
    TodayPageState base,
    TodayPageState? edge,
    double gap,
  ) {
    // The Evening offline frame draws its notice inside the content, over the
    // saved plan, rather than above the content the way the morning does.
    final eveningOffline =
        edge == TodayPageState.offline && controller.isEvening;
    return ClipRRect(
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
                  if (controller.syncRunning && base != TodayPageState.retrying)
                    _syncStrip(context),
                  _bar(context, base, edge: edge),
                  if (edge != null && !eveningOffline) _edgeBanner(edge),
                  Expanded(
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _onScroll,
                      child: _content(base, gap: gap, edge: edge),
                    ),
                  ),
                  TdTabBar(
                    nav: TdNav(
                      active: NavTab.today,
                      onTap: (tab) => Get.find<ShellNavController>().open(tab),
                    ),
                    capsule: editing ? null : _aboveTabs(base, edge),
                  ),
                ],
              ),
            ),
            if (controller.headerSwipe.value != 0) ...[
              Positioned(
                left: 0,
                right: 0,
                top: TdSize.sp40 + TdSize.sp14,
                bottom: 0,
                child: IgnorePointer(
                  child: ColoredBox(
                    color: context.td.onac.withValues(alpha: 0.4),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: TdSize.sp64 + TdSize.sp6,
                child: Center(child: _swipeHint()),
              ),
            ],
            _modal(context, state),
          ],
        ),
      ),
    );
  }

  /// The running workout, or the button that starts one, on every day.
  Widget _aboveTabs(TodayPageState base, TodayPageState? edge) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // A running workout is reachable from every Today state; under the live
      // hero only its Still going? question shows.
      LiveGlanceCapsule(underHero: _drawsHero(base, edge)),
      if (!controller.workoutRunning.value)
        Padding(
          padding: const EdgeInsets.only(bottom: TdSize.sp6),
          child: Builder(builder: _startButton),
        ),
    ],
  );

  /// The quiet way into a workout, under the day's own answer. Its fill is
  /// close to the light page, so light draws an edge around it.
  Widget _startButton(BuildContext context) {
    final button = TdButton(
      label: TodayCopy.startWorkout,
      icon: TdIcons.play,
      kind: ButtonKind.secondary,
      onPressed: _openSportChooser,
    );
    if (Theme.of(context).brightness == Brightness.dark) return button;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border.all(color: context.td.mut),
        borderRadius: BorderRadius.circular(TdSize.rButton),
      ),
      child: button,
    );
  }

  /// The sheet or dialog over the day, in the order Back closes them. A tap
  /// beside the Bluetooth dialog does not answer it.
  Widget _modal(BuildContext context, TodayPageState state) {
    final calendar = state == TodayPageState.calendarSheet;
    final bluetooth = state == TodayPageState.bluetoothOff;
    return TdModalLayer(
      label: calendar
          ? TodayCopy.monthYear(controller.calendarMonth.value)
          : bluetooth
          ? BluetoothOffCopy.title
          : TodayCopy.partialDay,
      onDismiss: calendar
          ? controller.closeCalendar
          : bluetooth
          ? null
          : controller.closePartialDaySheet,
      alignment: bluetooth ? Alignment.center : Alignment.bottomCenter,
      scrim: todayScrim(context),
      child: calendar
          ? TodayCalendarSheet(controller: controller)
          : bluetooth
          // OpenPencil draws the dialog a little below the screen's centre.
          ? Padding(
              padding: const EdgeInsets.only(top: TdSize.sp26 + TdSize.sp1),
              child: SingleChildScrollView(
                child: BluetoothOffDialog(
                  onLater: controller.dismissBluetoothPrompt,
                  onTurnOn: controller.turnBluetoothOn,
                ),
              ),
            )
          : controller.partialDaySheetOpen.value
          ? TodayPartialDaySheet(controller: controller)
          : null,
    );
  }

  /// True when the content under the bar draws the live workout hero.
  bool _drawsHero(TodayPageState state, TodayPageState? edge) {
    if (controller.isEvening && _eveningEdge(state, edge) != null) {
      return false;
    }
    return switch (state) {
      TodayPageState.loading ||
      TodayPageState.failedToLoad ||
      TodayPageState.noDataForDay ||
      TodayPageState.calendarSheet ||
      TodayPageState.bluetoothOff ||
      TodayPageState.stale ||
      TodayPageState.eveningWindDownSoon ||
      TodayPageState.eveningWindDownNow ||
      TodayPageState.waitingForSync ||
      TodayPageState.retrying => false,
      _ => true,
    };
  }

  bool get _pulling => controller.pullShowing && !controller.syncRunning;

  /// A downward drag on the content past the top of its scroll arms the pull
  /// and a release starts the sync. Only a finger pulls: a flick that runs
  /// into the top has no drag, and moving back up takes the pull back.
  bool _onScroll(ScrollNotification notification) {
    if (notification is OverscrollNotification) {
      if (notification.overscroll < 0 && notification.dragDetails != null) {
        controller.addSyncPull(-notification.overscroll);
      }
    } else if (notification is ScrollUpdateNotification) {
      if ((notification.scrollDelta ?? 0) > 0) controller.cancelSyncPull();
    } else if (notification is ScrollEndNotification) {
      controller.releaseSyncPull();
    }
    return false;
  }

  /// The top bar, plus the swipe that moves the page a day and the ghost bar
  /// the pull draws.
  Widget _bar(
    BuildContext context,
    TodayPageState state, {
    TodayPageState? edge,
  }) {
    final bar = _topBar(context, state, edge: edge);
    final swiping = controller.headerSwipe.value != 0;
    final Widget child;
    if (swiping) {
      child = _ghostBar(
        context,
        title: controller.swipeTargetTitle,
        arrow: controller.headerSwipe.value > 0
            ? TdIcons.arrowLeft
            : TdIcons.arrowRight,
      );
    } else if (_pulling) {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          _ghostBar(context, title: controller.title, faded: true),
          _releaseRow(context),
        ],
      );
    } else {
      child = bar;
    }
    // The detector stays mounted for every state so the updates and the
    // release of a swipe keep reaching it; only its child is swapped.
    return GestureDetector(
      key: const ValueKey('today-header-swipe'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) => controller.startHeaderSwipe(),
      onHorizontalDragUpdate: (details) =>
          controller.moveHeaderSwipe(details.delta.dx),
      onHorizontalDragEnd: (_) => controller.endHeaderSwipe(),
      onHorizontalDragCancel: controller.endHeaderSwipe,
      child: child,
    );
  }

  /// The outline the header leaves behind while a finger moves it.
  Widget _ghostBar(
    BuildContext context, {
    required String title,
    IconData? arrow,
    bool faded = false,
  }) {
    final td = context.td;
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(TdSize.rButton),
        border: Border.all(color: td.acx, width: 1.5),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: TdSize.sp6,
        children: [
          if (arrow != null) Icon(arrow, size: 20, color: td.acx),
          Opacity(
            opacity: faded ? 0.4 : 0.55,
            child: Text(
              title,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitleSm,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
                height: 20 / TdSize.fsTitleSm,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The row under the header while the page is pulled: what is left to do
  /// until the pull is deep enough, then the release.
  Widget _releaseRow(BuildContext context) {
    final td = context.td;
    final armed = controller.pullArmed;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 42),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: TdSize.sp10,
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: armed ? td.ac : td.well,
              borderRadius: BorderRadius.circular(TdSize.rPill),
            ),
            child: Icon(
              armed ? TdIcons.refreshCw : TdIcons.arrowDown,
              size: 20,
              color: armed ? td.onac : td.mut,
            ),
          ),
          Flexible(
            child: Text(
              armed ? TodayCopy.releaseToSync : TodayCopy.keepPulling,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
                height: 19 / TdSize.fsBodyLg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The hint the header swipe puts under the bar.
  Widget _swipeHint() => const TdToast(
    icon: TdIcons.moveHorizontal,
    label: TodayCopy.swipeHeader,
    size: TdToastSize.compact,
  );

  /// The running sync: where it has got to and the ten dots under it.
  Widget _syncStrip(BuildContext context) {
    final td = context.td;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 58),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: TdSize.sp8,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: TdSize.sp8,
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: td.ac,
                  borderRadius: BorderRadius.circular(TdSize.rTile),
                ),
                child: Icon(TdIcons.refreshCw, size: 15, color: td.onac),
              ),
              Flexible(
                child: Text(
                  TodayCopy.syncingRun(controller.syncRun),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: TdSize.sp6,
            children: [
              for (var index = 0; index < TodayController.syncDotCount; index++)
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: index < controller.syncDots ? td.ink : td.dl,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// The banner over the saved day: the last confirmed sync time and one way
  /// to try again.
  Widget _syncFailedBanner() => TdBanner(
    icon: TdIcons.refreshCw,
    title: controller.syncFailed == TodaySyncFailure.outOfRange
        ? TodayCopy.couldNotReachStrap
        : TodayCopy.couldNotSync,
    subtitle: TodayCopy.lastGoodSync(controller.lastSyncedAt.value),
    actionLabel: TodayCopy.retryAction,
    onAction: controller.retrySync,
    size: TdBannerSize.compact,
  );

  /// The warning dot beside `Not synced`: the off day's accent in either
  /// appearance mode, independent of the shown day's tone.
  Color _warningDotColor(BuildContext context) {
    final mode = Theme.of(context).brightness == Brightness.dark
        ? TdMode.dark
        : TdMode.light;
    return TdColors.of(mode, TdDayState.off).ac;
  }

  /// The banner over the saved page: the strap's low level, or the phone with
  /// no network and the way to try again.
  Widget _edgeBanner(TodayPageState state) => switch (state) {
    TodayPageState.batteryLow => TdBanner(
      icon: TdIcons.batteryLow,
      title: TodayCopy.batteryLow,
      subtitle: TodayCopy.batteryLine(controller.batteryPercent.value),
      actionLabel: TodayCopy.battery,
      onAction: _openStrap,
      size: TdBannerSize.notice,
      actionAccent: true,
    ),
    TodayPageState.offline => TdBanner(
      icon: TdIcons.wifiOff,
      title: TodayCopy.offline,
      subtitle: controller.stillOffline.value
          ? TodayCopy.stillOffline
          : TodayCopy.showingSavedDay,
      actionLabel: controller.retryingOffline.value
          ? TodayCopy.trying
          : TodayCopy.retryAction,
      onAction: controller.retryingOffline.value
          ? null
          : controller.retryOffline,
      size: TdBannerSize.notice,
      actionAccent: true,
    ),
    _ => const SizedBox.shrink(),
  };

  IconData get _batteryIcon =>
      TdIcons.batteryFor(controller.batteryPercent.value);

  Widget _topBar(
    BuildContext context,
    TodayPageState state, {
    TodayPageState? edge,
  }) {
    final td = context.td;
    if (editing) {
      return SizedBox(
        height: TdSize.sp24,
        child: TdTopBar(
          kind: TopBarKind.tab,
          title: controller.title,
          status: controller.offline
              ? TodayCopy.offline
              : TodayCopy.percent(controller.batteryPercent.value),
          statusDotColor: controller.offline ? td.df : null,
          statusIcon: controller.offline ? null : _batteryIcon,
        ),
      );
    }
    // The Evening edge pages draw the plain battery bar: no Edit entry, no
    // Plan pill and no Offline status.
    final eveningEdge =
        controller.isEvening &&
        (edge == TodayPageState.offline ||
            state == TodayPageState.loading ||
            state == TodayPageState.failedToLoad ||
            state == TodayPageState.noDataForDay);
    final onToday = controller.isTodaySelected ? null : controller.goToToday;
    if (eveningEdge) {
      return TdTopBar(
        onStatus: _openStrap,
        kind: TopBarKind.tab,
        title: controller.title,
        onPreviousDay: controller.showPreviousDay,
        onNextDay: controller.isTodaySelected ? null : controller.showNextDay,
        status: TodayCopy.percent(controller.batteryPercent.value),
        statusIcon: _batteryIcon,
      );
    }
    if (edge == TodayPageState.offline) {
      return TdTopBar(
        onStatus: _openStrap,
        kind: TopBarKind.tab,
        onToday: onToday,
        title: controller.title,
        onPreviousDay: controller.showPreviousDay,
        onNextDay: controller.isTodaySelected ? null : controller.showNextDay,
        status: TodayCopy.offline,
        statusColor: td.acx,
      );
    }
    final btOff = controller.strapChipState == TodayStrapChipState.bluetoothOff;
    if (state == TodayPageState.syncFailed) {
      return TdTopBar(
        onStatus: _openStrap,
        kind: TopBarKind.tab,
        title: controller.title,
        status: btOff ? TodayCopy.bluetoothOffChip : TodayCopy.notSyncedChip,
        statusDotColor: _warningDotColor(context),
      );
    }
    if (state == TodayPageState.waitingForSync ||
        state == TodayPageState.retrying) {
      return TodayStuckTopBar(
        controller: controller,
        state: state,
        onOpenStrap: _openStrap,
      );
    }
    final edgeColor = edge == TodayPageState.batteryLow ? td.acx : null;
    return switch (state) {
      TodayPageState.loading => TdTopBar(
        onStatus: _openStrap,
        kind: TopBarKind.todayEdit,
        onToday: onToday,
        title: controller.title,
        onPreviousDay: controller.showPreviousDay,
        onNextDay: controller.isTodaySelected ? null : controller.showNextDay,
        status: TodayCopy.ellipsis,
        statusMuted: true,
        onEdit: onEdit,
      ),
      // No day arrows: the failed bar's status and Edit fill the row, and the
      // header swipe still changes the day.
      TodayPageState.failedToLoad => TdTopBar(
        onStatus: controller.signedOut.value
            ? () => Get.toNamed<void>(Routes.server)
            : _openStrap,
        kind: TopBarKind.todayEdit,
        title: controller.title,
        onToday: onToday,
        status: controller.signedOut.value
            ? TodayCopy.signIn
            : TodayCopy.offline,
        statusDotColor: td.df,
        onEdit: onEdit,
      ),
      TodayPageState.noDataForDay => TdTopBar(
        onStatus: _openStrap,
        kind: TopBarKind.todayEdit,
        onToday: onToday,
        title: controller.title,
        onPreviousDay: controller.showPreviousDay,
        onNextDay: controller.isTodaySelected ? null : controller.showNextDay,
        status: controller.offline ? TodayCopy.offline : TodayCopy.dash,
        statusDotColor: controller.offline ? td.df : td.dim,
        onEdit: onEdit,
      ),
      TodayPageState.calendarSheet || TodayPageState.bluetoothOff => TdTopBar(
        onStatus: _openStrap,
        kind: TopBarKind.tab,
        title: controller.title,
        onPreviousDay: controller.showPreviousDay,
        onNextDay: controller.isTodaySelected ? null : controller.showNextDay,
        status: TodayCopy.percent(controller.batteryPercent.value),
        statusIcon: _batteryIcon,
      ),
      TodayPageState.stale => TdTopBar(
        onStatus: _openStrap,
        kind: TopBarKind.tab,
        onToday: onToday,
        title: controller.title,
        onPreviousDay: controller.showPreviousDay,
        onNextDay: controller.isTodaySelected ? null : controller.showNextDay,
        status: btOff
            ? TodayCopy.bluetoothOffChip
            : TodayCopy.daysAgo(controller.notSyncedDays ?? 0),
        statusDotColor: btOff ? _warningDotColor(context) : td.df,
      ),
      // The Evening plan pill sits where the morning edit entry does.
      TodayPageState.eveningWindDownSoon ||
      TodayPageState.eveningWindDownNow => TdTopBar(
        onStatus: _openStrap,
        kind: TopBarKind.eveningPlan,
        title: controller.title,
        onPreviousDay: controller.showPreviousDay,
        onNextDay: controller.isTodaySelected ? null : controller.showNextDay,
        status: btOff
            ? TodayCopy.bluetoothOffChip
            : TodayCopy.percent(controller.batteryPercent.value),
        statusDotColor: btOff ? _warningDotColor(context) : null,
        statusIcon: btOff ? null : _batteryIcon,
        statusColor: btOff ? null : edgeColor,
        onPlan: _openSleepPlan,
      ),
      // A saved copy on screen says so where the battery would sit.
      _ => TdTopBar(
        onStatus: _openStrap,
        kind: TopBarKind.tab,
        onToday: onToday,
        title: controller.title,
        onPreviousDay: controller.showPreviousDay,
        onNextDay: controller.isTodaySelected ? null : controller.showNextDay,
        status: btOff
            ? TodayCopy.bluetoothOffChip
            : controller.offline
            ? TodayCopy.offline
            : TodayCopy.percent(controller.batteryPercent.value),
        statusDotColor: btOff
            ? _warningDotColor(context)
            : controller.offline
            ? td.df
            : null,
        statusIcon: btOff || controller.offline ? null : _batteryIcon,
        statusColor: btOff ? null : edgeColor,
      ),
    };
  }

  Widget _content(
    TodayPageState state, {
    required double gap,
    TodayPageState? edge,
  }) {
    final evening = controller.isEvening ? _eveningEdge(state, edge) : null;
    final body = evening ?? _body(state, gap);
    // Any failed run says so, whatever page state it lands on.
    if (controller.syncFailed == null || state == TodayPageState.loading) {
      return body;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        _syncFailedBanner(),
        Expanded(child: body),
      ],
    );
  }

  Widget _body(TodayPageState state, double gap) {
    return switch (state) {
      // The loading frame scrolls so the sync strip above it, or a short
      // screen, never overflows it.
      TodayPageState.loading => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: TodayLoading(controller: controller),
      ),
      TodayPageState.failedToLoad => _failed(),
      TodayPageState.noDataForDay => _noData(),
      TodayPageState.calendarSheet ||
      TodayPageState.bluetoothOff => _underOverlay(),
      TodayPageState.stale => _stale(gap),
      TodayPageState.pastDaySelected => _standard(TodayHeroMode.pastDay, gap),
      TodayPageState.eveningWindDownSoon => _evening(
        TodayEveningPhase.windDownSoon,
      ),
      TodayPageState.eveningWindDownNow => _evening(
        TodayEveningPhase.windDownNow,
      ),
      TodayPageState.noReadinessScore => _standard(TodayHeroMode.noScore, gap),
      TodayPageState.waitingForSync => _stuck(TodayStuckSyncVariant.waiting),
      TodayPageState.retrying => _stuck(TodayStuckSyncVariant.retrying),
      _ => _standard(TodayHeroMode.score, gap),
    };
  }

  Widget _stuck(TodayStuckSyncVariant variant) => TodayStuckSyncBody(
    controller: controller,
    variant: variant,
    onSync: controller.syncNow,
    onOpenNight: _openNight,
    more: _journalRow(),
  );

  /// The four Evening edges OpenPencil draws, null for the rest of the page.
  ///
  /// The day's own load, failure, emptiness and the phone with no network each
  /// swap the Evening hero for the line OpenPencil draws: the evening is being
  /// prepared, could not be loaded, has no day data yet, or holds the saved
  /// plan. The top bar and nav stay the page's own.
  Widget? _eveningEdge(TodayPageState state, TodayPageState? edge) {
    if (edge == TodayPageState.offline) {
      return _pullable(
        Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          TdBanner(
            icon: TdIcons.wifiOff,
            title: TodayCopy.offline,
            subtitle: TodayCopy.lastPlanOnPhone,
            actionLabel: TodayCopy.plan,
            onAction: _openSleepPlan,
            size: TdBannerSize.notice,
            actionAccent: true,
          ),
          TodayEveningEmpty(
            title: TodayCopy.savedPlan,
            line: TodayCopy.lightsOutSaved(
              controller.bedtime ?? TodayCopy.dash,
            ),
          ),
          ..._journalRow(),
        ],
        ),
      );
    }
    return switch (state) {
      TodayPageState.loading => TodayEveningSkeleton(onPlan: _openSleepPlan),
      TodayPageState.failedToLoad => _pullable(
        Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          TdBanner(
            icon: TdIcons.cloudOff,
            title: TodayCopy.eveningUnavailable,
            subtitle: TodayCopy.couldNotLoadDay,
            actionLabel: TodayCopy.retryAction,
            onAction: controller.load,
            size: TdBannerSize.notice,
            actionAccent: true,
          ),
          const TodayEveningEmpty(
            title: TodayCopy.noEveningData,
            line: TodayCopy.tryLoadingAgain,
          ),
        ],
        ),
      ),
      TodayPageState.noDataForDay => _pullable(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp12,
          children: [
            TodayEveningEmpty(
              title: TodayCopy.quietTonight,
              line: TodayCopy.noDayDataYet,
              plan: true,
              planAccent: true,
              onPlan: _openSleepPlan,
              onSync: controller.syncNow,
            ),
            ..._journalRow(),
          ],
        ),
      ),
      _ => null,
    };
  }

  /// The Evening: the wind down hero, the day's stress, its load, steps and
  /// calories, then last night or the night's sleep debt.
  Widget _evening(TodayEveningPhase phase) => SingleChildScrollView(
    physics: const AlwaysScrollableScrollPhysics(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp12,
      children: [
        TodayWindDownCard(controller: controller, phase: phase),
        ..._journalRow(),
        _opens(TodayEveningStressCard(controller: controller), _openStress),
        TodayEveningDayCard(
          controller: controller,
          onAdd: _addActivity,
          onActivityTap: _openWorkout,
        ),
        ..._briefs(evening: true),
        if (controller.showsYourWeek)
          YourWeekCard(
            week: controller.weekSummary.value,
            dayKey: controller.selectedDayKey.value,
            stepGoal: controller.stepsGoal,
            onOpen: () => Get.toNamed<void>(
              Routes.yourWeekFor(controller.selectedDayKey.value),
            ),
          ),
        if (phase == TodayEveningPhase.windDownSoon)
          _opens(TodayLastNightCard(controller: controller), _openNight)
        else
          TodaySleepDebtCard(controller: controller),
      ],
    ),
  );

  /// The loaded day: hero, sleep and load, body, stress and the day's
  /// activities.
  Widget _standard(TodayHeroMode hero, double gap) => SingleChildScrollView(
    physics: const AlwaysScrollableScrollPhysics(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [
        // The live hero sits above the Recovery hero in one column, so no
        // workout leaves no gap above the page.
        LiveGlanceVisibility(
          builder: (context, showing) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: [
              if (showing && !editing) const LiveGlanceHero(),
              TodayHero(
                controller: controller,
                mode: hero,
                onTap: _openRecovery,
              ),
            ],
          ),
        ),
        if (!editing && controller.showPartialDay)
          TodayPartialDayStrip(controller: controller),
        if (!editing) ..._conditionalCards(),
        ..._cards(),
        if (footer case final footer?) footer,
      ],
    ),
  );

  /// The journal's row for the selected day; none when the server has no
  /// journal.
  List<Widget> _journalRow() {
    if (editing || !Get.isRegistered<JournalDayController>()) return const [];
    final journal = Get.find<JournalDayController>();
    return [if (journal.available.value) JournalTodayRow(controller: journal)];
  }

  /// The briefs the AI wrote, on today only.
  List<Widget> _briefs({bool evening = false}) {
    if (!controller.isTodaySelected ||
        !Get.isRegistered<TodayBriefsController>()) {
      return const [];
    }
    return todayBriefCards(
      Get.find<TodayBriefsController>(),
      onOpenAsk: onOpenAsk,
      evening: evening,
    );
  }

  /// The morning check-in while it shows, the journal and the briefs, between
  /// the hero and the layout's own cards.
  List<Widget> _conditionalCards() {
    return [
      if (controller.showsCheckIn && Get.isRegistered<CheckInController>())
        TodayCheckInCard(
          controller: Get.find<CheckInController>(),
          onRetry: _retryFailed,
        ),
      ..._journalRow(),
      ..._briefs(),
    ];
  }

  /// The layout's cards below the hero, pinned first. Sleep and load share a
  /// row, in the user's order, when they are neighbours; else each is full
  /// width.
  List<Widget> _cards({bool dimmed = false, bool stale = false}) {
    final cards = controller.visibleCards;
    if (cards.isEmpty) {
      return [
        TodayAllHiddenCard(onShowCards: onShowCards ?? controller.showAllCards),
      ];
    }
    final sleepAt = cards.indexOf(TodayCardId.sleep);
    final loadAt = cards.indexOf(TodayCardId.load);
    final paired =
        sleepAt >= 0 && loadAt >= 0 && (sleepAt - loadAt).abs() == 1;
    final second = !paired
        ? null
        : loadAt > sleepAt
        ? TodayCardId.load
        : TodayCardId.sleep;
    return [
      for (final id in cards)
        if (id != TodayCardId.stress || !stale)
          if (id != second)
            switch (id) {
              TodayCardId.sleep || TodayCardId.load => TodaySleepSteps(
                controller: controller,
                dimmed: dimmed,
                order: [id, ?second],
                onOpenSleep: _openSleep,
                onOpenSteps: _openSteps,
              ),
              TodayCardId.body => _opens(
                TodayBodyCard(
                  controller: controller,
                  onRetry: _retryFailed,
                  stale: stale,
                ),
                _openBody,
              ),
              TodayCardId.stress => _opens(
                TodayStressCard(controller: controller),
                _openStress,
              ),
              TodayCardId.day => TodayDayCard(
                controller: controller,
                stale: stale,
                compact: editing,
                showEdit: !editing,
                onEdit: onEdit,
                onAdd: editing ? null : _addActivity,
                onActivityTap: _openWorkout,
              ),
            },
      if (!editing)
        TodayCard(
          padding: const EdgeInsets.symmetric(
            horizontal: TdSize.sp14,
            vertical: TdSize.sp10,
          ),
          children: [
            TdListRow(
              icon: TdIcons.layoutGrid,
              label: TodayCopy.allMetrics,
              first: true,
              onTap: _openAllMetrics,
            ),
          ],
        ),
    ];
  }

  /// The stale day: a sync banner, the last saved day's cards in a quieter
  /// ink and no stress strip, which the day cannot support.
  Widget _stale(double gap) => SingleChildScrollView(
    physics: const AlwaysScrollableScrollPhysics(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [
        TodayNoticeStrip(
          icon: TdIcons.refreshCw,
          title: TodayCopy.notSyncedDays(controller.notSyncedDays ?? 0),
          subtitle: TodayCopy.showing(controller.displayedShortDay),
          action: TodayCopy.sync,
          onAction: controller.syncNow,
        ),
        TodayHero(
          controller: controller,
          mode: TodayHeroMode.stale,
          onTap: _openRecovery,
        ),
        ..._journalRow(),
        ..._cards(dimmed: true, stale: true),
        if (footer case final footer?) footer,
      ],
    ),
  );

  /// The page behind the calendar sheet and the Bluetooth dialog: the same
  /// cards without the entries the overlays cover.
  Widget _underOverlay() => SingleChildScrollView(
    physics: const AlwaysScrollableScrollPhysics(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        TodayHero(controller: controller),
        TodaySleepSteps(
          controller: controller,
          onOpenSleep: _openSleep,
          onOpenSteps: _openSteps,
        ),
        TodayBodyCard(controller: controller, onRetry: _retryFailed),
        TodayDayCard(
          controller: controller,
          showEdit: false,
          onAdd: _addActivity,
        ),
      ],
    ),
  );

  /// A state with little to show still scrolls, so a pull can sync it, and
  /// a large font does not overflow it.
  Widget _pullable(Widget child) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: child,
      ),
    ),
  );

  /// The failed day: the error card over the last good day and its empty grid.
  Widget _failed() => _pullable(
    Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          TodayErrorCard(
            signedOut: controller.signedOut.value,
            onRetry: controller.signedOut.value
                ? () => Get.toNamed<void>(Routes.server)
                : controller.load,
          ),
          TodayWaitingCard(
            waitingDays: controller.notSyncedDays,
            lastGoodDay: controller.newestSavedShortDay,
          ),
        ],
      ),
    ),
  );

  /// The empty day: the recovery skeleton over the sync card and what a sync
  /// would fill.
  Widget _noData() => _pullable(
    Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          TodayHero(
            controller: controller,
            mode: TodayHeroMode.empty,
            onTap: _openRecovery,
          ),
          TodaySyncCard(onSync: controller.syncNow),
          ..._journalRow(),
          const TodayAfterSyncCard(),
        ],
      ),
    ),
  );
}
