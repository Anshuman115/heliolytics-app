// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/day_bundle.dart';
import 'package:heliolytics/data/models/health_sample.dart';
import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/ai/ask_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/models/check_in.dart';
import 'package:heliolytics/data/services/health/check_ins_service.dart';
import 'package:heliolytics/data/services/health/steps_service.dart';
import 'package:heliolytics/data/services/health/week_summary_service.dart';
import 'package:heliolytics/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/goals_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/health/today_cards_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/strap/wear/wear_segments_service.dart';
import 'package:heliolytics/modules/ask/controllers/ask_controller.dart';
import 'package:heliolytics/modules/ask/views/ask_view.dart';
import 'package:heliolytics/modules/setup/controllers/first_sync_controller.dart';
import 'package:heliolytics/modules/shell/bindings/shell_binding.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/modules/shell/views/helio_shell.dart';
import 'package:heliolytics/modules/today/bindings/today_binding.dart';
import 'package:heliolytics/modules/today/bindings/your_week_binding.dart';
import 'package:heliolytics/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/modules/today/controllers/your_week_controller.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_view.dart';
import 'package:heliolytics/modules/today/views/your_week_view.dart';
import 'package:heliolytics/modules/trends/bindings/trends_binding.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trends_view.dart';
import 'package:heliolytics/modules/you/controllers/you_controller.dart';
import 'package:heliolytics/modules/you/views/you_view.dart';
import 'package:heliolytics/data/models/briefs.dart';
import 'package:heliolytics/data/services/ai/briefs_service.dart';
import 'package:heliolytics/data/services/ai/journal_service.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/memory_settings.dart';
import '../../ask/ask_test_support.dart';
import '../../live_glance/live_glance_test_support.dart' show registerLiveGlanceServices;
import '../../../support/test_server.dart';
import '../../../support/usage_support.dart';
import '../../journal/journal_test_support.dart';
import '../../today/today_test_support.dart';
import '../../you/you_test_support.dart';

class _MockSeries extends Mock implements MetricSeriesService {}

class _MockCheckIns extends Mock implements CheckInsService {}

class _MockBriefs extends Mock implements BriefsService {}

class _MockAlerts extends Mock implements BandAlertsService {}

void _stubLifecycle<T extends GetLifeCycleBase>(T service) {
  when(
    () => service.onStart,
  ).thenReturn(InternalFinalCallback<void>(callback: () {}));
  when(
    () => service.onDelete,
  ).thenReturn(InternalFinalCallback<void>(callback: () {}));
}

TodayFixture _putServices({DateTime? now, BandAlertsService? bandAlerts}) {
  final fixture = TodayFixture()..now = now;
  registerFallbackValue(const DayBundle());
  fixture.put();
  final series = _MockSeries();
  when(
    () => series.fetchSeriesForDay(any()),
  ).thenAnswer((_) async => const <HealthSample>[]);

  final checkIns = _MockCheckIns();
  when(() => checkIns.fetchDay(any())).thenAnswer(
    (_) async => const CheckIn(dayKey: '2026-11-30'),
  );
  when(() => checkIns.save(any(), any())).thenAnswer((_) async {});
  when(() => checkIns.changes).thenAnswer((_) => const Stream<String>.empty());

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
  ]) {
    _stubLifecycle(service);
  }

  Get.put<DailyMetricsService>(fixture.metrics);
  Get.put<MetricSeriesService>(series);
  Get.put<SleepService>(fixture.sleepService);
  Get.put(GoalsService(testServer()));
  Get.put(testUsage());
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
  Get.put<StrapDetectionService>(fixture.detection);
  Get.put<TodayDayKeyService>(fixture.dayKeyService);
  addTearDown(fixture.dayKeyService.onClose);
  Get.put<TodayLayoutStorage>(fixture.layout);
  Get.put<CheckInsService>(checkIns);
  Get.put(CheckInPendingStorage(testSettings));
  final journal = JournalFixture();
  Get.put<JournalService>(journal.service);
  Get.put(journal.drafts);
  final briefs = _MockBriefs();
  _stubLifecycle(briefs);
  when(
    () => briefs.fetchDay(any()),
  ).thenAnswer((_) async => const Briefs(dayKey: '2026-11-30'));
  Get.put<BriefsService>(briefs);
  Get.put<TodayCardsService>(fixture.cards);
  registerLiveGlanceServices();
  if (now != null) {
    Get.lazyPut<TodayController>(() => fixture.controller, tag: TodayBinding.tag);
  }

  when(() => fixture.recorder.notSaved).thenReturn(false.obs);
  when(() => fixture.auth.hasKey()).thenAnswer((_) async => false);
  when(() => fixture.auth.hasMac()).thenAnswer((_) async => false);
  when(
    () => fixture.band.snapshot,
  ).thenReturn(Rx(const BandSessionSnapshot()));
  when(() => fixture.sync.run).thenReturn(Rx(const SyncRunSnapshot()));
  when(() => fixture.sync.lastError).thenReturn(Rxn<String>());
  when(() => fixture.sync.scheduleAutoConnect()).thenAnswer((_) async {});
  final alerts = bandAlerts ?? _MockAlerts();
  _stubLifecycle(alerts);
  Get.put<BandAlertsService>(alerts);
  Get.lazyPut<YouController>(() => YouFixture.loaded().build());
  final ask = AskFixture();
  when(
    () => fixture.sleepService.fetchScore(any()),
  ).thenAnswer((_) async => throw noNetwork);
  when(
    () => fixture.activitiesService.fetchRange(any(), any()),
  ).thenAnswer((_) async => const []);
  Get.put<AskService>(ask.service);
  Get.put<AiSettingsService>(ask.ai);
  return fixture;
}

Widget _shellApp({required NavTab tab}) {
  return GetMaterialApp(
    theme: tdTheme(TdMode.light, TdDayState.on),
    initialRoute: Routes.home,
    getPages: [
      GetPage<void>(
        name: Routes.home,
        page: () => const HelioShell(),
        binding: BindingsBuilder(() {
          ShellBinding().dependencies();
          Get.find<ShellNavController>().go(tab);
        }),
      ),
      GetPage<void>(
        name: Routes.yourWeek,
        page: () => const YourWeekView(),
        binding: YourWeekBinding(),
      ),
      GetPage<void>(
        name: Routes.setupFirstSync,
        page: () => const Text('first sync'),
      ),
    ],
  );
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(Get.reset);

  testWidgets('only the visible cards load; weekly detail waits for its route', (
    tester,
  ) async {
    final fixture = _putServices(now: istAt(14, 0));
    tester.view.physicalSize = const Size(1800, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_shellApp(tab: NavTab.today));
    await tester.pumpAndSettle();

    expect(find.byType(TodayView), findsOneWidget);
    expect(find.byType(TrendsView, skipOffstage: false), findsNothing);
    expect(find.byType(YouView, skipOffstage: false), findsNothing);
    expect(Get.isPrepared<TrendsController>(tag: TrendsBinding.tag), isTrue);
    expect(Get.isPrepared<YouController>(), isTrue);
    expect(Get.isPrepared<CheckInController>(), isTrue);
    verifyNever(() => Get.find<CheckInsService>().fetchDay(any()));
    verify(() => fixture.weekService.fetchWeek(any())).called(1);
    verify(() => fixture.notesService.fetchDay(any())).called(1);

    Get.toNamed<void>(Routes.yourWeekFor(yesterdayKey));
    await tester.pumpAndSettle();
    expect(find.byType(YourWeekView), findsOneWidget);
    final detail = Get.find<YourWeekController>(tag: YourWeekBinding.tag);
    expect(detail.dayKey, yesterdayKey);
    verify(() => fixture.weekService.fetchWeek(detail.weekStart)).called(1);
    Get.back<void>();
    await tester.pumpAndSettle();
    expect(find.byType(TodayView), findsOneWidget);
    expect(Get.isRegistered<YourWeekController>(tag: YourWeekBinding.tag), isFalse);
  });

  testWidgets('alerts left on start only after the automatic sync', (
    tester,
  ) async {
    final alerts = _MockAlerts();
    final fixture = _putServices(now: istAt(14, 0), bandAlerts: alerts);
    final synced = Completer<void>();
    when(
      () => fixture.sync.scheduleAutoConnect(),
    ).thenAnswer((_) => synced.future);

    await tester.pumpWidget(_shellApp(tab: NavTab.today));
    await tester.pumpAndSettle();
    verifyNever(alerts.start);

    synced.complete();
    await tester.pump();
    verify(alerts.start).called(1);
  });

  testWidgets('a hidden check-in still sends a queued answer on launch', (
    tester,
  ) async {
    _putServices(now: istAt(14, 0));
    final pending = Get.find<CheckInPendingStorage>();
    await pending.save(yesterdayKey, 4);
    await tester.pumpWidget(_shellApp(tab: NavTab.today));
    await tester.pumpAndSettle();
    verify(() => Get.find<CheckInsService>().save(yesterdayKey, 4)).called(1);
    expect(await pending.read(), isEmpty);
  });

  testWidgets('first Trends link selects its metric and survives tab switches', (
    tester,
  ) async {
    _putServices();
    tester.view.physicalSize = const Size(1800, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_shellApp(tab: NavTab.today));
    await tester.pumpAndSettle();
    final nav = Get.find<ShellNavController>();
    Get.toNamed<void>(Routes.setupFirstSync);
    await tester.pumpAndSettle();
    await nav.open(NavTab.trends, metric: 'stress', dayKey: yesterdayKey);
    await tester.pumpAndSettle();
    final trends = Get.find<TrendsController>(tag: TrendsBinding.tag);
    expect(find.byType(TrendsView), findsOneWidget);
    expect(trends.metric.value, TrendsMetric.stress);
    expect(trends.dayKey.value, yesterdayKey);
    nav.go(NavTab.you);
    await tester.pumpAndSettle();
    final you = Get.find<YouController>();
    nav.go(NavTab.trends);
    await tester.pumpAndSettle();
    expect(Get.find<TrendsController>(tag: TrendsBinding.tag), same(trends));
    expect(trends.dayKey.value, yesterdayKey);
    nav.go(NavTab.you);
    await tester.pumpAndSettle();
    expect(Get.find<YouController>(), same(you));
  });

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
    // The clock sits above the page, on the shell's own colour.
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
      TdColors.lightOn.bg,
    );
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

  testWidgets('Ask loads when opened, keeps its draft, and Back leads to Today', (
    tester,
  ) async {
    _putServices();
    tester.view.physicalSize = const Size(1800, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_shellApp(tab: NavTab.today));
    await tester.pumpAndSettle();
    expect(Get.isRegistered<AskController>(), isTrue);
    verifyNever(() => Get.find<AiSettingsService>().refreshSettings());

    await tester.tap(find.byIcon(TdIcons.messagesSquare));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'How did I sl');
    Get.find<ShellNavController>().go(NavTab.you);
    await tester.pumpAndSettle();
    Get.find<ShellNavController>().go(NavTab.ask);
    await tester.pumpAndSettle();
    expect(find.text('How did I sl'), findsOneWidget);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(TodayView), findsOneWidget);
    expect(find.byType(AskView), findsNothing);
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

    await tester.pumpWidget(_shellApp(tab: NavTab.today));
    await tester.pumpAndSettle();

    final shell = Get.find<ShellNavController>()..go(NavTab.trends);
    await tester.pumpAndSettle();
    shell.go(NavTab.you);
    await tester.pumpAndSettle();
    final today = Get.find<TodayController>(tag: 'today-tab');
    final trends = Get.find<TrendsController>(tag: TrendsBinding.tag);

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
      Get.find<TrendsController>(tag: TrendsBinding.tag),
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

  testWidgets('a hidden tab holds its motion still and goes on when it shows', (
    tester,
  ) async {
    _putServices();
    tester.view.physicalSize = const Size(1800, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_shellApp(tab: NavTab.today));
    await tester.pumpAndSettle();
    final nav = Get.find<ShellNavController>()..go(NavTab.trends);
    await tester.pumpAndSettle();
    nav.go(NavTab.today);
    await tester.pumpAndSettle();

    final target = find
        .descendant(of: find.byType(TodayView), matching: find.byType(TdNav))
        .first;
    final tab = find
        .descendant(of: target, matching: find.byType(TdTap))
        .first;
    final state = tester.state(tab);
    double dim() => tester
        .widget<FadeTransition>(
          find
              .descendant(
                of: find.byElementPredicate(
                  (element) =>
                      element is StatefulElement && element.state == state,
                  skipOffstage: false,
                ),
                matching: find.byType(FadeTransition, skipOffstage: false),
                skipOffstage: false,
              )
              .first,
        )
        .opacity
        .value;

    final finger = await tester.startGesture(tester.getCenter(tab));
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pump(const Duration(milliseconds: 20));
    final midway = dim();
    expect(midway, inExclusiveRange(0.55, 1));

    nav.go(NavTab.trends);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(dim(), midway);

    nav.go(NavTab.today);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(dim(), closeTo(0.55, 0.001));
    expect(tester.state(tab), same(state));
    await finger.cancel();
    await tester.pumpAndSettle();
  });
}
