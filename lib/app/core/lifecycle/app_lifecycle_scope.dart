import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/band_alerts/band_alerts_provider.dart';
import 'package:heliolytics/health/data/selected_day_provider.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';

/// Reconnects the strap on resume, releases it on pause, and rolls "today" over after a
/// suspension that crossed IST midnight.
class AppLifecycleScope extends ConsumerStatefulWidget {
  final Widget child;

  const AppLifecycleScope({super.key, required this.child});

  @override
  ConsumerState<AppLifecycleScope> createState() => _AppLifecycleScopeState();
}

class _AppLifecycleScopeState extends ConsumerState<AppLifecycleScope>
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
    final band = ref.read(bandSessionProvider.notifier);
    switch (state) {
      case AppLifecycleState.resumed:
        band.onAppResumed();
        // At most one alert activation per resume; the service serializes it.
        unawaited(ref.read(bandAlertsProvider.notifier).onAppResumed());
        refreshTodayDayKey(ref);
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        band.onAppPaused();
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
