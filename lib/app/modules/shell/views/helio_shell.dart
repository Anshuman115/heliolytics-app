// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/lifecycle/app_lifecycle_scope.dart';
import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_tab_view.dart';
import 'package:heliolytics/app/modules/today/views/today_tab_view.dart';
import 'package:heliolytics/app/modules/you/views/you_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The app shell: the three tabs and the strap lifecycle.
///
/// Each tab draws its own top bar and bottom nav, as OpenPencil draws them, so the
/// shell holds the selected page and nothing else.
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
    NavTab.you => const YouView(),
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
        body: Obx(
          () => SafeArea(
            top: true,
            bottom: false,
            child: IndexedStack(
              index: _nav.tab.value.index,
              children: [for (final tab in NavTab.values) _page(tab)],
            ),
          ),
        ),
      ),
    );
  }
}
