import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/sync/session_state.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/sync/sync_orchestrator.dart';
import 'package:heliolytics/onboarding/auth_key_screen.dart';
import 'package:heliolytics/onboarding/device_scan_screen.dart';
import 'package:heliolytics/onboarding/intro_screen.dart';
import 'package:heliolytics/profile/profile_screen.dart';
import 'package:heliolytics/profile/profile_overview_screen.dart';
import 'package:heliolytics/onboarding/setup_bluetooth_screen.dart';
import 'package:heliolytics/onboarding/setup_permission_screen.dart';
import 'package:heliolytics/onboarding/setup_connect_screen.dart';
import 'package:heliolytics/onboarding/setup_backfill_days_screen.dart';
import 'package:heliolytics/band_alerts/band_alerts_app_pattern_screen.dart';
import 'package:heliolytics/band_alerts/band_alerts_apps_screen.dart';
import 'package:heliolytics/band_alerts/band_alerts_call_pattern_screen.dart';
import 'package:heliolytics/api/config/api_settings_screen.dart';
import 'package:heliolytics/settings/app_logs_screen.dart';
import 'package:heliolytics/band_alerts/band_alerts_settings_screen.dart';
import 'package:heliolytics/strap/dump/diagnostics_screen.dart';
import 'package:heliolytics/settings/about_screen.dart';
import 'package:heliolytics/health/activity/activity_detail_screen.dart';
import 'package:heliolytics/health/monitor/health_monitor_screen.dart';
import 'package:heliolytics/health/stress/stress_monitor_screen.dart';
import 'package:heliolytics/health/metric/metric_detail_screen.dart';
import 'package:heliolytics/app/helio_shell.dart';
import 'package:heliolytics/app/routes.dart';
import 'package:heliolytics/health/activity/activity_detail_payload.dart';

final _rootKey = GlobalKey<NavigatorState>();

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.onDispose(refresh.dispose);
  ref.listen(syncOrchestratorProvider, (prev, next) {
    final authChanged =
        prev?.state != next.state &&
        (prev?.state == SessionState.noAuthKey ||
            next.state == SessionState.noAuthKey);
    if (authChanged) refresh.value++;
  });
  ref.listen(onboardingProvider, (prev, next) {
    if (prev?.onboardingComplete != next.onboardingComplete) refresh.value++;
  });

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.home,
    refreshListenable: refresh,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final onboarding = ref.read(onboardingProvider);
      if (!onboarding.onboardingComplete) {
        if (loc == Routes.intro || loc == Routes.profile) return null;
        return Routes.intro;
      }
      final snap = ref.read(syncOrchestratorProvider);
      final onAuth = loc == Routes.auth;
      if (snap.state == SessionState.noAuthKey && !onAuth) return Routes.auth;
      if (snap.state != SessionState.noAuthKey && onAuth) return Routes.home;
      return null;
    },
    routes: [
      GoRoute(path: Routes.auth, builder: (_, __) => const AuthKeyScreen()),
      GoRoute(path: Routes.intro, builder: (_, __) => const IntroScreen()),
      GoRoute(path: Routes.profile, builder: (_, __) => const ProfileScreen()),
      GoRoute(
        path: Routes.profileView,
        builder: (_, __) => const ProfileOverviewScreen(),
      ),
      GoRoute(path: Routes.home, builder: (_, __) => const HelioShell()),
      GoRoute(
        path: Routes.healthMonitorPattern,
        builder: (_, s) => HealthMonitorScreen(
          dayKey: s.pathParameters[Routes.dayKeyParam]!,
        ),
      ),
      GoRoute(
        path: Routes.stressPattern,
        builder: (_, s) =>
            StressMonitorScreen(dayKey: s.pathParameters[Routes.dayKeyParam]!),
      ),
      GoRoute(
        path: Routes.metricPattern,
        builder: (_, s) => MetricDetailScreen(
          dayKey: s.pathParameters[Routes.dayKeyParam]!,
          metricId: s.pathParameters[Routes.metricIdParam]!,
        ),
      ),
      GoRoute(
        path: Routes.activityDetail,
        builder: (_, s) {
          final extra = s.extra;
          return ActivityDetailScreen(
            payload: extra is ActivityDetailPayload ? extra : null,
          );
        },
      ),
      GoRoute(
        path: Routes.settingsApi,
        builder: (_, __) => const ApiSettingsScreen(),
      ),
      GoRoute(
        path: Routes.settingsAuthKey,
        builder: (_, __) => const AuthKeyScreen(settingsMode: true),
      ),
      GoRoute(
        path: Routes.settingsLogs,
        builder: (_, __) => const AppLogsScreen(),
      ),
      GoRoute(
        path: Routes.settingsBandAlerts,
        builder: (_, __) => const BandAlertsSettingsScreen(),
      ),
      GoRoute(
        path: Routes.settingsDiagnostics,
        builder: (_, __) => const DiagnosticsScreen(),
      ),
      GoRoute(
        path: Routes.settingsAbout,
        builder: (_, __) => const AboutScreen(),
      ),
      GoRoute(
        path: Routes.settingsBandAlertsApps,
        builder: (_, __) => const BandAlertsAppsScreen(),
      ),
      GoRoute(
        path: Routes.settingsBandAlertsCallPattern,
        builder: (_, __) => const BandAlertsCallPatternScreen(),
      ),
      GoRoute(
        path: Routes.settingsBandAlertsAppPattern,
        builder: (_, s) {
          final extra = s.extra;
          if (extra is BandAlertsAppPatternArgs) {
            return BandAlertsAppPatternScreen(args: extra);
          }
          return const BandAlertsAppsScreen();
        },
      ),
      GoRoute(
        path: Routes.setupBluetooth,
        builder: (_, __) => const SetupBluetoothScreen(),
      ),
      GoRoute(
        path: Routes.setupPermission,
        builder: (_, __) => const SetupPermissionScreen(),
      ),
      GoRoute(
        path: Routes.setupScan,
        builder: (_, __) => const DeviceScanScreen(),
      ),
      GoRoute(
        path: Routes.setupConnect,
        builder: (_, __) => const SetupConnectScreen(),
      ),
      GoRoute(
        path: Routes.setupBackfillDays,
        builder: (_, __) => const SetupBackfillDaysScreen(),
      ),
    ],
  );
});
