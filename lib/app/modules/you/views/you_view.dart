// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/live_glance/views/live_glance_capsule.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/modules/you/controllers/you_controller.dart';
import 'package:heliolytics/app/modules/you/views/you_baselines_card.dart';
import 'package:heliolytics/app/modules/you/views/you_copy.dart';
import 'package:heliolytics/app/modules/you/views/you_entry_pills.dart';
import 'package:heliolytics/app/modules/you/views/you_menu_card.dart';
import 'package:heliolytics/app/modules/you/views/you_profile_hero.dart';
import 'package:heliolytics/app/modules/you/views/you_records_card.dart';
import 'package:heliolytics/app/modules/you/views/you_strap_card.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// You & settings › You: the profile, the 30-day baselines and records, the
/// two entries, the strap row and the settings list.
class YouView extends GetView<YouController> {
  const YouView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Obx(() {
      final banner = _banner(controller.pageState);
      final profileFailed = controller.profileFailed;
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
                child: _page(context, banner, profileFailed),
              ),
            ),
          ),
        ],
      );
    });
  }

  /// The page rows, all but the tab bar.
  List<Widget> _rows(
    BuildContext context,
    Widget? banner,
    bool profileFailed,
  ) => [
    TdTopBar(
      kind: TopBarKind.youSettings,
      title: YouCopy.title,
      status: YouCopy.batteryPercent(controller.batteryPercent.value),
      onSettings: () => Get.toNamed<void>(Routes.settings),
    ),
    if (banner != null) banner,
    if (profileFailed)
      TdLoadFailed(
        caption: YouCopy.profileCaption,
        title: YouCopy.noProfile,
        message: YouCopy.profileDidNotLoad,
        tryAgainLabel: YouCopy.tryAgain,
        onTryAgain: controller.retryProfile,
        spacing: TdSize.sp8,
      )
    else
      YouProfileHero(controller: controller),
    YouBaselinesCard(controller: controller),
    YouRecordsCard(controller: controller),
    YouEntryPills(
      onGoals: () => Get.toNamed<void>(Routes.goals),
      onHabitAge: () => Get.toNamed<void>(Routes.habitAge(controller.todayKey)),
    ),
    YouStrapCard(controller: controller),
    YouMenuCard(controller: controller),
  ];

  Widget _tabBar() => TdTabBar(
    nav: TdNav(
      active: NavTab.you,
      onTap: (tab) => Get.find<ShellNavController>().open(tab),
    ),
    capsule: const LiveGlanceCapsule(gap: TdSize.sp8),
  );

  /// The rows scroll when they outgrow the screen, and the tab bar stays
  /// pinned at the bottom.
  Widget _page(BuildContext context, Widget? banner, bool profileFailed) {
    final gap = banner == null ? TdSize.sp8 : TdSize.sp7;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: gap,
              children: _rows(context, banner, profileFailed),
            ),
          ),
        ),
        SizedBox(height: gap),
        _tabBar(),
      ],
    );
  }

  /// The strip OpenPencil adds above the hero: the saved copy, or the setup strip for
  /// the two blocked states.
  Widget? _banner(YouPageState state) => switch (state) {
    YouPageState.offline => TdBanner(
      icon: TdIcons.cloudOff,
      title: YouCopy.offlineTitle,
      subtitle: YouCopy.offlineSub,
      actionLabel: YouCopy.retry,
      onAction: controller.load,
      size: TdBannerSize.offline,
    ),
    YouPageState.bandSetup => const TdBanner(
      icon: TdIcons.bell,
      title: YouCopy.alertsNeedSetup,
      subtitle: YouCopy.grantNotifications,
      actionLabel: YouCopy.open,
    ),
    YouPageState.cloudMissing => const TdBanner(
      icon: TdIcons.cloud,
      title: YouCopy.cloudApiRequired,
      subtitle: YouCopy.addUrlAndKey,
      actionLabel: YouCopy.setUp,
    ),
    _ => null,
  };
}
