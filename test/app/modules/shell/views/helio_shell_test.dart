// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/data/services/sync/sync_status_provider.dart';
import 'package:heliolytics/app/modules/shell/controllers/helio_nav_provider.dart';
import 'package:heliolytics/app/modules/shell/views/helio_shell.dart';
import 'package:heliolytics/app/modules/strap/controllers/strap_health_config_provider.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/health/data/selected_day_provider.dart';
import 'package:heliolytics/band_alerts/band_alerts_provider.dart';

class _MockDailyMetrics extends Mock implements DailyMetricsService {}

class _MockSeries extends Mock implements MetricSeriesService {}

class _MockSleep extends Mock implements SleepService {}

class _MockNormal extends Mock implements YourNormalService {}

class _MockNotes extends Mock implements NotesService {}

class _MockActivities extends Mock implements ActivitiesService {}

class _MockAuth extends Mock implements AuthKeyStorage {}

class _MockProfileStorage extends Mock implements UserProfileStorage {}

class _MockSyncService extends Mock implements SyncOrchestratorService {}

class _MockBandService extends Mock implements BandSessionService {}

class _MockAlertsService extends Mock implements BandAlertsService {}

void _stubLifecycle<T extends GetLifeCycleBase>(T service) {
  when(
    () => service.onStart,
  ).thenReturn(InternalFinalCallback<void>(callback: () {}));
  when(
    () => service.onDelete,
  ).thenReturn(InternalFinalCallback<void>(callback: () {}));
}

class _FakeStrapHealthConfig extends StrapHealthConfigNotifier {
  @override
  StrapHealthConfigState build() => const StrapHealthConfigState();

  @override
  Future<void> load() async {}
}

void main() {
  tearDown(Get.reset);

  testWidgets('the Health tab shows the tagged Trends page', (tester) async {
    final dailyMetrics = _MockDailyMetrics();
    final series = _MockSeries();
    final sleep = _MockSleep();
    final activities = _MockActivities();
    final auth = _MockAuth();
    final profile = _MockProfileStorage();
    final sync = _MockSyncService();
    final band = _MockBandService();
    final alerts = _MockAlertsService();

    when(() => dailyMetrics.fetchDay(any())).thenAnswer((_) async => null);
    when(() => activities.fetchDay(any())).thenAnswer((_) async => []);
    when(() => auth.hasKey()).thenAnswer((_) async => false);
    when(() => auth.hasMac()).thenAnswer((_) async => false);
    when(() => profile.isOnboardingComplete()).thenAnswer((_) async => false);
    when(() => profile.readProfile()).thenAnswer((_) async => null);
    when(() => sync.run).thenReturn(Rx(const SyncRunSnapshot()));
    when(() => sync.lastError).thenReturn(Rxn<String>());
    when(() => sync.scheduleAutoConnect()).thenAnswer((_) async {});
    when(() => band.snapshot).thenReturn(Rx(const BandSessionSnapshot()));
    when(() => alerts.alerts).thenReturn(Rx(const BandAlertsState()));

    for (final service in [dailyMetrics, series, sleep, activities]) {
      _stubLifecycle(service);
    }
    Get.put<DailyMetricsService>(dailyMetrics);
    Get.put<MetricSeriesService>(series);
    Get.put<SleepService>(sleep);
    Get.put<ActivitiesService>(activities);
    final normal = _MockNormal();
    _stubLifecycle(normal);
    Get.put<YourNormalService>(normal);
    final notes = _MockNotes();
    _stubLifecycle(notes);
    Get.put<NotesService>(notes);

    tester.view.physicalSize = const Size(1800, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          helioNavProvider.overrideWith((ref) => HelioTab.health),
          selectedDayKeyProvider.overrideWith((ref) => '2026-11-30'),
          dayBundleProvider.overrideWith(
            (ref, dayKey) async => const DayBundle(),
          ),
          apiConfiguredProvider.overrideWith((ref) async => true),
          syncStatusProvider.overrideWith((ref) async => const SyncStatus()),
          authKeyStorageProvider.overrideWith((ref) => auth),
          userProfileStorageProvider.overrideWith((ref) => profile),
          syncOrchestratorServiceProvider.overrideWith((ref) => sync),
          bandSessionServiceProvider.overrideWith((ref) => band),
          bandAlertsServiceProvider.overrideWith((ref) => alerts),
          strapHealthConfigProvider.overrideWith(
            () => _FakeStrapHealthConfig(),
          ),
        ],
        child: MaterialApp(
          theme: tdTheme(TdMode.light, TdDayState.on),
          home: const HelioShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TrendsView), findsOneWidget);
    final view = tester.widget<TrendsView>(find.byType(TrendsView));
    expect(view.tag, 'trends-tab');
    expect(Get.isRegistered<TrendsController>(tag: 'trends-tab'), isTrue);
  });
}
