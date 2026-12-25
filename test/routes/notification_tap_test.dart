import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/hr_detail.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/notifications/notification_response.dart';
import 'package:heliolytics/data/services/notifications/reminder_rules.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/workouts/workout_live_glance.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/routes/app_pages.dart';
import 'package:heliolytics/core/lifecycle/first_shown.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/routes/notification_tap.dart';

import '../modules/body/body_test_support.dart' show FakeLiveHr;
import '../support/getx_test_helpers.dart';
import '../support/setup_state_support.dart';

class _Plugin extends Mock implements FlutterLocalNotificationsPlugin {}

/// What Get calls on a service or controller it is handed.
mixin _Registrable {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _Metrics extends Mock with _Registrable implements DailyMetricsService {}

class _Series extends Mock with _Registrable implements MetricSeriesService {}

class _Normal extends Mock with _Registrable implements YourNormalService {}

class _Notes extends Mock with _Registrable implements NotesService {}

class _Trends extends Mock with _Registrable implements TrendsService {}

class _Auth extends Mock with _Registrable implements AuthKeyStorage {}

class _Sync extends Mock with _Registrable implements SyncOrchestratorService {}

class _MockRecorder extends Mock
    with _Registrable
    implements WorkoutRecorderService {}

class _MockNav extends Mock with _Registrable implements ShellNavController {}

NotificationResponse _tap(String? payload, {String? actionId}) =>
    NotificationResponse(
      notificationResponseType: NotificationResponseType.selectedNotification,
      payload: payload,
      actionId: actionId,
    );

const _day = '2026-01-10';

void main() {
  late _MockRecorder recorder;
  late _MockNav nav;
  late MockSetupStateService setup;

  setUpAll(() => registerFallbackValue(NavTab.today));
  setUp(() => setNotificationTapHandler(openNotification));
  tearDownAll(() => setNotificationTapHandler(null));

  setUp(() {
    recorder = _MockRecorder();
    nav = _MockNav();
    setup = MockSetupStateService();
    when(() => recorder.isRunning).thenReturn(false);
    when(
      () => nav.open(
        any(),
        metric: any(named: 'metric'),
        dayKey: any(named: 'dayKey'),
      ),
    ).thenAnswer((_) async {});
    when(() => setup.onboardingDone).thenReturn(true.obs);
    when(() => setup.hasKey).thenReturn(true.obs);
  });

  tearDown(resetGetx);

  Future<void> pumpApp(WidgetTester tester, {String? token = 'token'}) async {
    Get.put(
      ServerConnection(
        origin: Uri.https('server.invalid'),
        serverId: 'server',
        token: token,
      ),
    );
    Get.put<SetupStateService>(setup);
    Get.put<WorkoutRecorderService>(recorder);
    Get.put<ShellNavController>(nav);
    await tester.pumpWidget(
      GetMaterialApp(
        getPages: [
          for (final name in [
            Routes.home,
            Routes.bodyPattern,
            Routes.stressPattern,
            Routes.workoutLive,
            Routes.strap,
          ])
            GetPage(name: name, page: () => const SizedBox()),
        ],
        initialRoute: Routes.home,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a tap while running opens the page of the alert type', (
    tester,
  ) async {
    await pumpApp(tester);

    for (final (type, route) in [
      ('highHeartRate', Routes.body(_day)),
      ('lowHeartRate', Routes.body(_day)),
      ('irregularRhythm', Routes.body(_day)),
      ('highStress', Routes.stress(_day)),
    ]) {
      onNotificationResponse(_tap('health-alert:$type:$_day'));
      await tester.pumpAndSettle();
      expect(Get.currentRoute, route, reason: type);

      Get.back<void>();
      await tester.pumpAndSettle();
      expect(Get.currentRoute, Routes.home, reason: type);
    }

    onNotificationResponse(_tap('health-alert:lowOxygen:$_day'));
    verify(
      () => nav.open(NavTab.trends, metric: 'spo2', dayKey: _day),
    ).called(1);
  });

  testWidgets('a reminder tap opens Strap or Today', (tester) async {
    await pumpApp(tester);

    for (final reminder in [
      Reminder.lowBattery,
      Reminder.strapOff,
      Reminder.oldSync,
    ]) {
      onNotificationResponse(_tap(reminder.payload));
      await tester.pumpAndSettle();
      expect(Get.currentRoute, Routes.strap, reason: reminder.name);
      Get.back<void>();
      await tester.pumpAndSettle();
    }

    onNotificationResponse(_tap(Reminder.checkIn.payload));
    verify(() => nav.open(NavTab.today)).called(1);
  });

  testWidgets('a tap over a workout keeps the workout page', (tester) async {
    await pumpApp(tester);
    Get.toNamed<void>(Routes.workoutLive);
    await tester.pumpAndSettle();

    onNotificationResponse(_tap('health-alert:lowOxygen:$_day'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.body(_day));
    verifyNever(
      () => nav.open(
        any(),
        metric: any(named: 'metric'),
        dayKey: any(named: 'dayKey'),
      ),
    );
    Get.back<void>();
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.workoutLive);
  });

  testWidgets('a tap that started the app opens over the first page', (
    tester,
  ) async {
    await pumpApp(tester);
    final plugin = _Plugin();
    when(plugin.getNotificationAppLaunchDetails).thenAnswer(
      (_) async => NotificationAppLaunchDetails(
        true,
        notificationResponse: _tap('health-alert:highStress:$_day'),
      ),
    );

    openNotificationThatStartedTheApp(plugin);
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.stress(_day));

    Get.back<void>();
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.home);
  });

  testWidgets('a tap that starts the screen of a running app is read only '
      'once the app shows', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    final plugin = _Plugin();
    when(plugin.getNotificationAppLaunchDetails).thenAnswer(
      (_) async => NotificationAppLaunchDetails(
        true,
        notificationResponse: _tap('health-alert:highStress:$_day'),
      ),
    );
    unawaited(
      firstShown().then((_) => openNotificationThatStartedTheApp(plugin)),
    );
    await pumpApp(tester);
    verifyNever(plugin.getNotificationAppLaunchDetails);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.stress(_day));
  });

  testWidgets('a tap on a running app with no screen opens its page', (
    tester,
  ) async {
    await pumpApp(tester);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }

    onNotificationResponse(_tap('health-alert:highStress:$_day'));
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.stress(_day));
  });

  testWidgets('nothing opens while sign-in or setup is due', (tester) async {
    await pumpApp(tester, token: null);
    onNotificationResponse(_tap('health-alert:highStress:$_day'));

    Get.find<ServerConnection>().status.value = ServerStatus.signedIn;
    when(() => setup.onboardingDone).thenReturn(false.obs);
    onNotificationResponse(_tap('health-alert:highStress:$_day'));

    when(() => setup.onboardingDone).thenReturn(true.obs);
    when(() => setup.hasKey).thenReturn(false.obs);
    onNotificationResponse(_tap('health-alert:lowOxygen:$_day'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.home);
    verifyNever(
      () => nav.open(
        any(),
        metric: any(named: 'metric'),
        dayKey: any(named: 'dayKey'),
      ),
    );
  });

  testWidgets('an unknown payload is ignored', (tester) async {
    await pumpApp(tester);

    for (final payload in [
      null,
      '',
      'pause',
      'health-alert',
      'health-alert:fever:$_day',
      'health-alert:highStress:2026-02-30',
      'other:highStress:$_day',
    ]) {
      onNotificationResponse(_tap(payload));
      await tester.pumpAndSettle();
      expect(Get.currentRoute, Routes.home, reason: '$payload');
    }
  });

  testWidgets('an alert of another day shows that day, and Back the old one', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 810);
    addTearDown(tester.view.reset);
    final metrics = _Metrics();
    final series = _Series();
    final normal = _Normal();
    final notes = _Notes();
    final trends = _Trends();
    final auth = _Auth();
    final liveHr = FakeLiveHr();
    when(
      () => metrics.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async => const []);
    when(
      () => series.fetchHrDetail(any()),
    ).thenAnswer((_) async => const HrDetail());
    when(() => normal.fetchDay(any())).thenThrow(
      const ApiException(
        type: ApiFailureType.notFound,
        path: '/api/your-normal',
        code: ApiException.unservedRouteCode,
      ),
    );
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => const DayNotes(dayKey: _day, notes: {}));
    when(() => trends.stressDay(any())).thenAnswer(
      (call) async =>
          StressDaySummary(dayKey: call.positionalArguments.first as String),
    );
    when(auth.readMac).thenAnswer((_) async => null);
    when(auth.readLastFetchAt).thenAnswer((_) async => null);
    when(auth.readBattery).thenAnswer((_) async => null);
    when(setup.takeColdStartResume).thenReturn(null);
    when(() => setup.connected).thenReturn(true);

    Get.put(
      ServerConnection(
        origin: Uri.https('server.invalid'),
        serverId: 'server',
        token: 'token',
      ),
    );
    Get.put<SetupStateService>(setup);
    Get.put<DailyMetricsService>(metrics);
    Get.put<MetricSeriesService>(series);
    Get.put<YourNormalService>(normal);
    Get.put<NotesService>(notes);
    Get.put<TrendsService>(trends);
    Get.put<AuthKeyStorage>(auth);
    Get.put<LiveHrService>(liveHr);
    Get.put<SyncOrchestratorService>(_Sync());
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        getPages: [
          GetPage(name: Routes.home, page: () => const SizedBox()),
          for (final page in AppPages.pages)
            if (page.name == Routes.bodyPattern ||
                page.name == Routes.stressPattern)
              page,
        ],
        initialRoute: Routes.home,
      ),
    );

    for (final (type, route) in [
      ('highHeartRate', Routes.body),
      ('highStress', Routes.stress),
    ]) {
      Get.toNamed<void>(route('2026-01-09'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Fri 9 Jan'), findsWidgets, reason: type);
      // The open page's heart rate run, which the fake does not publish.
      liveHr.set(const LiveHrState(phase: LiveHrPhase.waiting));
      final stops = liveHr.stops;

      onNotificationResponse(_tap('health-alert:$type:$_day'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sat 10 Jan'), findsWidgets, reason: type);
      expect(find.textContaining('Fri 9 Jan'), findsNothing, reason: type);

      Get.back<void>();
      await tester.pumpAndSettle();
      expect(find.textContaining('Fri 9 Jan'), findsWidgets, reason: type);
      expect(find.textContaining('Sat 10 Jan'), findsNothing, reason: type);
      // The page left on screen keeps its live heart rate.
      expect(liveHr.stops, stops, reason: type);

      Get.back<void>();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a workout action still reaches the workout', (tester) async {
    await pumpApp(tester);
    final glance = LocalWorkoutGlance(plugin: _Plugin());
    final actions = <WorkoutGlanceAction>[];
    glance.setActionHandler((action) async => actions.add(action));
    addTearDown(() => glance.setActionHandler(null));

    onNotificationResponse(_tap(null, actionId: 'pause'));

    expect(actions, [WorkoutGlanceAction.pause]);
    expect(Get.currentRoute, Routes.home);
  });
}
