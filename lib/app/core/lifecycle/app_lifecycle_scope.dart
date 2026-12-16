import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';

/// Reconnects the strap on resume, takes today's day key again, and releases
/// the strap on pause.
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
        // A suspended app can sleep through midnight; take the day again.
        Get.find<TodayDayKeyService>().refresh();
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
