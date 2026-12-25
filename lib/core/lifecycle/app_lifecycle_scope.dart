import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/notifications/phone_reminders_service.dart';
import 'package:heliolytics/data/services/strap/actions/strap_background_link_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';

/// Reconnects the strap on resume, takes today's day key again, runs the
/// automatic sync, and releases the strap on pause.
class AppLifecycleScope extends StatefulWidget {
  final Widget child;

  const AppLifecycleScope({super.key, required this.child});

  @override
  State<AppLifecycleScope> createState() => _AppLifecycleScopeState();
}

class _AppLifecycleScopeState extends State<AppLifecycleScope>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final band = Get.find<BandSessionService>();
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(band.onAppResumed());
        // At most one alert activation per resume; the service serializes it.
        final alerts = Get.find<BandAlertsService>()..start();
        unawaited(alerts.onAppResumed());
        // The association can be removed in Android settings.
        unawaited(Get.find<StrapBackgroundLinkService>().refresh());
        // A suspended app can sleep through midnight; take the day again.
        Get.find<TodayDayKeyService>().refresh();
        unawaited(Get.find<ReleaseService>().checkIfDue());
        unawaited(Get.find<PhoneRemindersService>().sync());
        // The cooldown, busy and setup guards are the service's own, and
        // alerts holding the strap step aside for the run.
        unawaited(Get.find<SyncOrchestratorService>().scheduleAutoConnect());
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        unawaited(band.onAppPaused());
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
