// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/live_glance/views/live_glance_capsule.dart';
import 'package:heliolytics/app/modules/live_glance/views/live_glance_visibility.dart';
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
      return ClipRRect(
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
            child: _page(context, banner),
          ),
        ),
      );
    });
  }

  /// The page rows, all but the tab bar.
  List<Widget> _rows(BuildContext context, Widget? banner) => [
    TdTopBar(
      kind: TopBarKind.youSettings,
      title: YouCopy.title,
      status: YouCopy.batteryPercent(controller.batteryPercent.value),
      onSettings: () => Get.toNamed<void>(Routes.settings),
    ),
    if (banner != null) banner,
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

  /// A live workout grows the page past the screen. Then the rows scroll and
  /// the capsule and the tab bar stay pinned; otherwise the bar closes the
  /// column exactly where Pen draws it.
  Widget _page(BuildContext context, Widget? banner) {
    final gap = banner == null ? TdSize.sp8 : TdSize.sp7;
    return LiveGlanceVisibility(
      builder: (context, showing) {
        if (!showing) {
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: gap,
              children: [..._rows(context, banner), _tabBar()],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              fit: FlexFit.loose,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: gap,
                  children: _rows(context, banner),
                ),
              ),
            ),
            SizedBox(height: gap),
            _tabBar(),
          ],
        );
      },
    );
  }

  /// The setup strip Pen adds above the hero for the two blocked states.
  static Widget? _banner(YouPageState state) => switch (state) {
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
