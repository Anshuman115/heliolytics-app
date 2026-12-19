// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/models/nudges.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/models/check_in.dart';
import 'package:heliolytics/app/data/services/health/check_ins_service.dart';
import 'package:heliolytics/app/data/services/health/steps_service.dart';
import 'package:heliolytics/app/data/services/health/week_summary_service.dart';
import 'package:heliolytics/app/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/nudges_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/services/strap/wear/wear_segments_service.dart';
import 'package:heliolytics/app/modules/setup/controllers/first_sync_controller.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/modules/shell/views/helio_shell.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/strap_alert_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_view.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';
import 'package:heliolytics/app/modules/you/controllers/you_controller.dart';
import 'package:heliolytics/app/modules/you/views/you_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../today/today_test_support.dart';
import '../../you/you_test_support.dart';

class _MockSeries extends Mock implements MetricSeriesService {}

class _MockCheckIns extends Mock implements CheckInsService {}

class _MockNudges extends Mock implements NudgesService {}

class _MockPending extends Mock implements CheckInPendingStorage {}

void _stubLifecycle<T extends GetLifeCycleBase>(T service) {
  when(
    () => service.onStart,
  ).thenReturn(InternalFinalCallback<void>(callback: () {}));
  when(
    () => service.onDelete,
  ).thenReturn(InternalFinalCallback<void>(callback: () {}));
}

/// Registers every service the shell's tabs read, with Today's mocks behind
/// them. The shell builds all four tabs, so both pages need them.
TodayFixture _putServices() {
  final fixture = TodayFixture();
  registerFallbackValue(const DayBundle());
  fixture.put();
  final series = _MockSeries();
  when(
    () => series.fetchSeriesForDay(any()),
  ).thenAnswer((_) async => const <HealthSample>[]);

  final checkIns = _MockCheckIns();
  final pending = _MockPending();
  when(() => checkIns.fetchDay(any())).thenAnswer(
    (_) async => const CheckIn(dayKey: '2026-11-30'),
  );
  when(() => checkIns.save(any(), any())).thenAnswer((_) async {});
  when(() => checkIns.changes).thenAnswer((_) => const Stream<String>.empty());
  when(() => pending.read()).thenAnswer((_) async => const <String, int>{});
  when(() => pending.save(any(), any())).thenAnswer((_) async {});
  when(() => pending.clear(any())).thenAnswer((_) async {});

  final nudges = _MockNudges();
  when(() => nudges.fetchHealthDay(any(), allowFixture: false)).thenAnswer(
    (_) async => const Nudges(),
  );

  for (final service in <GetLifeCycleBase>[
    fixture.metrics,
    fixture.sleepService,
    fixture.activitiesService,
    fixture.normalService,
    fixture.notesService,
    series,
    fixture.band,
    fixture.sync,
    fixture.reminder,
    fixture.stepsService,
    fixture.weekService,
    fixture.wearService,
    fixture.recorder,
    fixture.profile,
    checkIns,
    pending,
    nudges,
  ]) {
    _stubLifecycle(service);
  }

  Get.put<DailyMetricsService>(fixture.metrics);
  Get.put<MetricSeriesService>(series);
  Get.put<SleepService>(fixture.sleepService);
  Get.put<ActivitiesService>(fixture.activitiesService);
  Get.put<ProfileService>(fixture.profile);
  Get.put(
    TrendsService(
      dailyMetrics: Get.find<DailyMetricsService>(),
      series: Get.find<MetricSeriesService>(),
      sleep: Get.find<SleepService>(),
      activities: Get.find<ActivitiesService>(),
    ),
  );
  Get.put<YourNormalService>(fixture.normalService);
  Get.put<NotesService>(fixture.notesService);
  Get.put<AuthKeyStorage>(fixture.auth);
  Get.put<BandSessionService>(fixture.band);
  Get.put<SyncOrchestratorService>(fixture.sync);
  Get.put<DailyBundleCacheStorage>(fixture.cache);
  Get.put<ConnectivityState>(fixture.connectivity);
  Get.put<WindDownReminderStorage>(fixture.reminder);
  Get.put<StepsService>(fixture.stepsService);
  Get.put<WeekSummaryService>(fixture.weekService);
  Get.put<WearSegmentsService>(fixture.wearService);
  Get.put<WorkoutRecorderService>(fixture.recorder);
  Get.put<TodayDayKeyService>(fixture.dayKeyService);
  addTearDown(fixture.dayKeyService.onClose);
  Get.put<TodayLayoutStorage>(fixture.layout);
  Get.put<CheckInsService>(checkIns);
  Get.put<NudgesService>(nudges);
  Get.put<CheckInPendingStorage>(pending);

  when(() => fixture.auth.hasKey()).thenAnswer((_) async => false);
  when(() => fixture.auth.hasMac()).thenAnswer((_) async => false);
  when(
    () => fixture.band.snapshot,
  ).thenReturn(Rx(const BandSessionSnapshot()));
  when(() => fixture.sync.run).thenReturn(Rx(const SyncRunSnapshot()));
  when(() => fixture.sync.lastError).thenReturn(Rxn<String>());
  when(() => fixture.sync.scheduleAutoConnect()).thenAnswer((_) async {});
  YouFixture.loaded().put();
  return fixture;
}

Widget _shellApp({required NavTab tab}) {
  Get.put<ShellNavController>(ShellNavController());
  Get.find<ShellNavController>().tab.value = tab;
  return GetMaterialApp(
    theme: tdTheme(TdMode.light, TdDayState.on),
    home: const HelioShell(),
  );
}

void main() {
  tearDown(Get.reset);

  testWidgets('the Trends tab shows the tagged Trends page', (tester) async {
    _putServices();

    tester.view.physicalSize = const Size(1800, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _shellApp(tab: NavTab.trends),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TrendsView), findsOneWidget);
    final view = tester.widget<TrendsView>(find.byType(TrendsView));
    expect(view.tag, 'trends-tab');
    expect(Get.isRegistered<TrendsController>(tag: 'trends-tab'), isTrue);
  });

  testWidgets('the home tab shows the Today page', (tester) async {
    _putServices();

    tester.view.physicalSize = const Size(1800, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _shellApp(tab: NavTab.today),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TodayView), findsOneWidget);
    expect(tester.widget<TodayView>(find.byType(TodayView)).tag, 'today-tab');
    expect(Get.isRegistered<TodayController>(tag: 'today-tab'), isTrue);
    expect(find.byType(TrendsView), findsNothing);
  });

  testWidgets('the You tab shows the You page', (tester) async {
    _putServices();

    tester.view.physicalSize = const Size(1800, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _shellApp(tab: NavTab.you),
    );
    await tester.pumpAndSettle();

    expect(find.byType(YouView), findsOneWidget);
    expect(Get.isRegistered<YouController>(), isTrue);
    expect(find.byType(TodayView), findsNothing);
  });

  testWidgets('the nav on Today opens the Trends tab', (tester) async {
    _putServices();

    tester.view.physicalSize = const Size(1800, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _shellApp(tab: NavTab.today),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(TdNav),
        matching: find.byIcon(TdIcons.grip),
      ),
    );
    await tester.pumpAndSettle();

    expect(Get.find<ShellNavController>().tab.value, NavTab.trends);
    expect(find.byType(TrendsView), findsOneWidget);
  });

  testWidgets('Back on the Trends tab returns to Today, not out of the app', (
    tester,
  ) async {
    _putServices();

    tester.view.physicalSize = const Size(1800, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_shellApp(tab: NavTab.trends));
    await tester.pumpAndSettle();

    final handled = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(handled, isTrue);
    expect(Get.find<ShellNavController>().tab.value, NavTab.today);
    expect(find.byType(TodayView), findsOneWidget);
    expect(find.byType(HelioShell), findsOneWidget);
  });

  testWidgets('a day change on Today moves the strap alert row', (
    tester,
  ) async {
    _putServices();

    tester.view.physicalSize = const Size(1800, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _shellApp(tab: NavTab.today),
    );
    await tester.pumpAndSettle();

    final today = Get.find<TodayController>(tag: 'today-tab');
    final strapAlert = Get.find<StrapAlertController>();
    expect(strapAlert.dayKey, today.selectedDayKey.value);

    await today.selectDay('2026-11-29');
    await tester.pumpAndSettle();

    expect(strapAlert.dayKey, '2026-11-29');
  });

  testWidgets('Start syncing from You returns to the same shell', (
    tester,
  ) async {
    final fixture = _putServices();
    when(
      () => fixture.sync.startSetupSync(),
    ).thenAnswer((_) async => const SyncAccepted());

    tester.view.physicalSize = const Size(1800, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.home,
        getPages: [
          GetPage<void>(
            name: Routes.home,
            page: () => const HelioShell(),
            binding: BindingsBuilder(
              () => Get.put<ShellNavController>(ShellNavController()),
            ),
          ),
          GetPage<void>(
            name: Routes.setupFirstSync,
            page: () => const Text('first sync'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final shell = Get.find<ShellNavController>()..go(NavTab.you);
    await tester.pumpAndSettle();
    final today = Get.find<TodayController>(tag: 'today-tab');
    final trends = Get.find<TrendsController>(tag: ShellNavController.trendsTag);

    unawaited(Get.toNamed<void>(Routes.setupFirstSync));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.setupFirstSync);

    unawaited(FirstSyncController(sync: fixture.sync).start());
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.home);
    expect(find.byType(HelioShell), findsOneWidget);
    expect(find.text('first sync'), findsNothing);
    expect(Get.find<ShellNavController>(), same(shell));
    expect(shell.tab.value, NavTab.today);
    expect(Get.find<TodayController>(tag: 'today-tab'), same(today));
    expect(
      Get.find<TrendsController>(tag: ShellNavController.trendsTag),
      same(trends),
    );
    expect(find.byType(TodayView), findsOneWidget);

    Get.closeAllSnackbars();
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(TdNav),
        matching: find.byIcon(TdIcons.grip),
      ),
    );
    await tester.pumpAndSettle();

    expect(shell.tab.value, NavTab.trends);
    expect(find.byType(TrendsView), findsOneWidget);
  });
}
