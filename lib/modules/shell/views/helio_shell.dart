// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/lifecycle/app_lifecycle_scope.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/modules/ask/views/ask_view.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/modules/trends/bindings/trends_binding.dart';
import 'package:heliolytics/modules/trends/views/trends_view.dart';
import 'package:heliolytics/modules/today/views/today_tab_view.dart';
import 'package:heliolytics/modules/you/views/you_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The app shell: the four tabs and the strap lifecycle.
///
/// Each tab draws its own top bar and bottom nav, as OpenPencil draws them, so the
/// shell holds the selected page and nothing else. Back on any other tab
/// returns to Today; only Back on Today leaves the app.
class HelioShell extends StatefulWidget {
  const HelioShell({super.key});

  @override
  State<HelioShell> createState() => _HelioShellState();
}

class _HelioShellState extends State<HelioShell> {
  final ShellNavController _nav = Get.find<ShellNavController>();
  final _visited = {NavTab.today};

  Widget _page(NavTab tab) => switch (tab) {
    NavTab.today => TodayTabView(
      onOpenActivity: () => Get.toNamed<void>(Routes.workoutSportChooser),
      onOpenAsk: () => _nav.open(NavTab.ask),
    ),
    NavTab.trends => const TrendsView(tag: TrendsBinding.tag),
    NavTab.ask => const AskView(),
    NavTab.you => const YouView(),
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final alerts = Get.find<BandAlertsService>();
      // Alerts left on start after the sync, so they never take the strap
      // first, and also when the sync returns early.
      unawaited(
        Get.find<SyncOrchestratorService>().scheduleAutoConnect().whenComplete(
          alerts.start,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppLifecycleScope(
      child: Scaffold(
        // Fills the strip behind the clock, which the pages leave free.
        backgroundColor: context.td.bg,
        body: Obx(() {
          final selected = _nav.tab.value;
          _visited.add(selected);
          return PopScope(
            canPop: selected == NavTab.today,
            onPopInvokedWithResult: (didPop, _) {
              // Back closes a sheet the tab draws before it leaves the tab.
              if (!didPop && !_nav.closeTabSheet()) _nav.go(NavTab.today);
            },
            child: SafeArea(
              top: true,
              bottom: false,
              child: TdNavScope(
                selected: selected,
                child: IndexedStack(
                  index: selected.index,
                  children: [
                    for (final tab in NavTab.values)
                      if (_visited.contains(tab))
                        // A hidden tab keeps its state but draws no frames.
                        TickerMode(enabled: tab == selected, child: _page(tab))
                      else
                        const SizedBox.shrink(),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
