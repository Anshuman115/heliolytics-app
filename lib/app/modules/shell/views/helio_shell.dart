// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/lifecycle/app_lifecycle_scope.dart';
import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/modules/shell/views/helio_bottom_nav.dart';
import 'package:heliolytics/app/modules/trends/views/trends_tab_view.dart';
import 'package:heliolytics/app/modules/today/views/today_tab_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/settings/settings_hub_screen.dart';

/// The app shell: the three bottom-nav destinations and the strap lifecycle.
class HelioShell extends StatefulWidget {
  const HelioShell({super.key});

  @override
  State<HelioShell> createState() => _HelioShellState();
}

class _HelioShellState extends State<HelioShell> {
  final ShellNavController _nav = Get.find<ShellNavController>();

  Widget _page(NavTab tab) => switch (tab) {
    NavTab.today => TodayTabView(
      onOpenSettings: () => Get.toNamed<void>(Routes.cloudApi),
      onOpenActivity: () => Get.toNamed<void>(Routes.workoutSportChooser),
    ),
    NavTab.trends => const TrendsTabView(),
    NavTab.you => const SettingsHubScreen(),
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.find<SyncOrchestratorService>().scheduleAutoConnect();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppLifecycleScope(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Obx(() {
          final tab = _nav.tab.value;
          return Stack(
            children: [
              SafeArea(
                top: true,
                bottom: false,
                child: IndexedStack(
                  index: tab.index,
                  children: [for (final t in NavTab.values) _page(t)],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: HelioBottomNav(
                  selected: tab,
                  onChanged: _nav.go,
                  onOrbTap: () => _nav.open(NavTab.you),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}
