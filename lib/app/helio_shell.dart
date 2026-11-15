import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/app/routes.dart';
import 'package:heliolytics/sync/sync_orchestrator.dart';
import 'package:heliolytics/ui/components/helio_bottom_nav.dart';
import 'package:heliolytics/app/app_lifecycle_scope.dart';
import 'package:heliolytics/health/activity/activity_hub_screen.dart';
import 'package:heliolytics/health/monitor/health_hub_screen.dart';
import 'package:heliolytics/health/home/home_screen.dart';
import 'package:heliolytics/settings/settings_hub_screen.dart';
import 'package:heliolytics/app/helio_nav_provider.dart';

class HelioShell extends ConsumerStatefulWidget {
  const HelioShell({super.key});

  @override
  ConsumerState<HelioShell> createState() => _HelioShellState();
}

class _HelioShellState extends ConsumerState<HelioShell> {
  static const _pages = [
    HomeScreen(),
    HealthHubScreen(),
    ActivityHubScreen(),
    SettingsHubScreen(),
  ];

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
              child: IndexedStack(index: tab, children: _pages),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: HelioBottomNav(
                index: tab,
                onChanged: (i) => ref.read(helioNavProvider.notifier).state = i,
                onOrbTap: () => context.push(Routes.profileView),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
