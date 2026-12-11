import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator.dart';
import 'package:heliolytics/app/modules/shell/views/helio_bottom_nav.dart';
import 'package:heliolytics/app/core/lifecycle/app_lifecycle_scope.dart';
import 'package:heliolytics/app/modules/activity/views/activity_tab_view.dart';
import 'package:heliolytics/app/modules/trends/views/trends_tab_view.dart';
import 'package:heliolytics/app/modules/today/views/today_tab_view.dart';
import 'package:heliolytics/settings/settings_hub_screen.dart';
import 'package:heliolytics/app/modules/shell/controllers/helio_nav_provider.dart';

class HelioShell extends ConsumerStatefulWidget {
  const HelioShell({super.key});

  @override
  ConsumerState<HelioShell> createState() => _HelioShellState();
}

class _HelioShellState extends ConsumerState<HelioShell> {
  Widget _page(HelioTab tab) => switch (tab) {
    HelioTab.home => TodayTabView(
      onOpenSettings: () => goToHelioTab(ref, HelioTab.more),
      onOpenActivity: () => goToHelioTab(ref, HelioTab.activity),
    ),
    HelioTab.health => const TrendsTabView(),
    HelioTab.activity => const ActivityTabView(),
    HelioTab.more => const SettingsHubScreen(),
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(syncOrchestratorProvider.notifier).scheduleAutoConnect();
    });
  }

  @override
  Widget build(BuildContext context) {
    final tab = ref.watch(helioNavProvider);

    return AppLifecycleScope(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            SafeArea(
              top: true,
              bottom: false,
              child: IndexedStack(
                index: tab.index,
                children: [for (final t in HelioTab.values) _page(t)],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: HelioBottomNav(
                selected: tab,
                onChanged: (next) => goToHelioTab(ref, next),
                onOrbTap: () => Get.toNamed(Routes.profileView),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
