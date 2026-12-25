// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/floors_day.dart';
import 'package:heliolytics/data/models/on_your_feet_day.dart';
import 'package:heliolytics/data/models/night_vitals.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/recovery_time_summary.dart';
import 'package:heliolytics/data/models/regularity_day.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/steps.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/models/vo2_max_day.dart';
import 'package:heliolytics/data/models/distance_day.dart';
import 'package:heliolytics/data/models/verdict.dart';
import 'package:heliolytics/data/models/your_normal.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/health/steps_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/modules/health_metrics/controllers/floors_controller.dart';
import 'package:heliolytics/modules/health_metrics/controllers/night_vitals_controller.dart';
import 'package:heliolytics/modules/health_metrics/controllers/on_your_feet_controller.dart';
import 'package:heliolytics/modules/health_metrics/controllers/recovery_contributors_controller.dart';
import 'package:heliolytics/modules/health_metrics/controllers/regularity_controller.dart';
import 'package:heliolytics/modules/health_metrics/controllers/steps_controller.dart';
import 'package:heliolytics/modules/health_metrics/controllers/distance_controller.dart';
import 'package:heliolytics/modules/health_metrics/controllers/vo2_max_controller.dart';
import 'package:heliolytics/modules/health_metrics/controllers/your_normal_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/floors_view.dart';
import 'package:heliolytics/modules/health_metrics/views/night_vitals_view.dart';
import 'package:heliolytics/modules/health_metrics/views/on_your_feet_view.dart';
import 'package:heliolytics/modules/health_metrics/views/recovery_contributors_view.dart';
import 'package:heliolytics/modules/health_metrics/views/regularity_view.dart';
import 'package:heliolytics/modules/health_metrics/views/steps_view.dart';
import 'package:heliolytics/modules/health_metrics/views/distance_view.dart';
import 'package:heliolytics/modules/health_metrics/views/vo2_max_view.dart';
import 'package:heliolytics/modules/health_metrics/views/your_normal_view.dart';
import 'package:heliolytics/routes/app_pages.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../core/support/component_harness.dart';
import '../support/getx_test_helpers.dart';
import '../support/hr_zones_support.dart';
import '../support/setup_state_support.dart';
import '../support/test_server.dart';
import '../support/memory_settings.dart';

class _StubSteps extends StepsService {
  _StubSteps() : super(testServer());

  final List<String> fetched = [];

  @override
  Future<StepsDay> fetchDay(String dayKey) async {
    fetched.add(dayKey);
    return StepsDay(dayKey: dayKey, goal: 10000, usualByNow: 6100);
  }
}

class _StubHealthMetrics extends HealthMetricsService {
  _StubHealthMetrics() : super(testServer());

  final List<String> fetched = [];
  final List<String> regularities = [];
  final List<String> vo2Fetched = [];
  final List<String> distanceFetched = [];

  @override
  Future<FloorsDay> fetchFloors(String dayKey) async {
    fetched.add(dayKey);
    return FloorsDay(
      dayKey: dayKey,
      total: 12,
      goal: 10,
      asOfAt: DateTime.utc(2026, 11, 30, 9, 40),
    );
  }

  @override
  Future<RegularityDay> fetchRegularity(String dayKey) async {
    regularities.add(dayKey);
    return RegularityDay(
      dayKey: dayKey,
      index: 84,
      nightsUsed: 28,
      usual: const RegularityUsual(onset: '23:05', wake: '06:50'),
    );
  }

  @override
  Future<Vo2MaxDay> fetchVo2Max(String dayKey) async {
    vo2Fetched.add(dayKey);
    return Vo2MaxDay(
      dayKey: dayKey,
      source: Vo2MaxOrigin.strapWorkout,
      value: 46.4,
      unit: 'ml/kg/min',
      valueDay: dayKey,
      band: const Vo2MaxBand(label: 'Good', low: 42, high: 47),
    );
  }

  @override
  Future<DistanceDay> fetchDistance(String dayKey) async {
    distanceFetched.add(dayKey);
    return DistanceDay(
      dayKey: dayKey,
      totalM: 8400,
      routeIds: const ['act_01J'],
      hourly: const [DistanceHour(hour: 7, routeM: 5900)],
    );
  }

  @override
  Future<OnYourFeetDay> fetchOnYourFeet(String dayKey) async {
    fetched.add(dayKey);
    return OnYourFeetDay(
      dayKey: dayKey,
      totals: const OnYourFeetTotals(
        walkMin: 130,
        standMin: 438,
        runMin: 12,
        sitMin: 365,
        onFeetMin: 580,
      ),
      coverage: const OnYourFeetCoverage(recordedMin: 945),
      hourly: const [OnYourFeetHour(hour: 9, walkMin: 6, standMin: 36)],
    );
  }
}

class _StubProfile extends ProfileService {
  _StubProfile()
    : super(
        testServer(),
        phone: UserProfileStorage(testSettings),
      );

  @override
  Future<UserProfileDetails> fetchProfile() async => UserProfileDetails(
    birthDate: DateTime.utc(1990, 4, 12),
    sex: 'male',
    heightCm: 178,
  );
}

class _StubActivities extends ActivitiesService {
  _StubActivities() : super(testServer());

  @override
  Future<List<ActivityMetric>> fetchDay(String dayKey) async => [
    ActivityMetric(
      id: 'act_01J',
      kind: ActivityKind.workout,
      dayKey: dayKey,
      startedAt: DateTime.utc(2026, 11, 30, 1, 40),
      endedAt: DateTime.utc(2026, 11, 30, 2, 22),
      durationSec: 2520,
      sportType: 1,
      sportName: 'Outdoor Running',
      hasDetail: false,
    ),
  ];
}

class _StubNormal extends YourNormalService {
  _StubNormal() : super(testServer());

  final List<String> fetched = [];

  @override
  Future<YourNormal> fetchDay(String dayKey) async {
    fetched.add(dayKey);
    return YourNormal(
      dayKey: dayKey,
      baseline: const YourNormalBaseline(nights: 14, of: 14),
      signals: const [
        YourNormalSignal(
          id: 'hrv',
          label: 'HRV',
          today: 52,
          low: 38,
          high: 58,
          nightsCounted: 28,
        ),
      ],
    );
  }
}

class _StubSleep extends SleepService {
  _StubSleep() : super(testServer());

  final List<String> nights = [];

  @override
  Future<SleepDay?> fetchDay(String dayKey) async => null;

  @override
  Future<NightVitals> fetchNightVitals(String dayKey) async {
    nights.add(dayKey);
    return NightVitals(
      dayKey: dayKey,
      sleepStart: DateTime.utc(2026, 11, 29, 17, 28),
      sleepEnd: DateTime.utc(2026, 11, 30, 1, 14),
      hrMin: 47,
      hrMinAt: DateTime.utc(2026, 11, 29, 22, 10),
      hrAvgAsleep: 54,
      hrv: 52,
      hrSeries: [
        NightVitalsPoint(ts: DateTime.utc(2026, 11, 29, 18), value: 58),
        NightVitalsPoint(ts: DateTime.utc(2026, 11, 30, 1), value: 47),
      ],
      breathSeries: [
        NightVitalsPoint(ts: DateTime.utc(2026, 11, 29, 18), value: 14.2),
      ],
    );
  }
}

class _StubNotes extends NotesService {
  _StubNotes() : super(testServer());

  final List<String> fetched = [];

  @override
  Future<DayNotes> fetchDay(String dayKey) async {
    fetched.add(dayKey);
    return DayNotes(dayKey: dayKey);
  }
}

class _StubMetrics extends DailyMetricsService {
  _StubMetrics() : super(testServer());

  final List<String> fetched = [];
  final List<String> ranges = [];

  @override
  Future<DayMetric?> fetchDay(String dayKey) async {
    fetched.add(dayKey);
    return DayMetric(dayKey: dayKey, steps: 7480);
  }

  @override
  Future<List<DayMetric>> fetchRange({
    required String from,
    required String to,
  }) async {
    ranges.add('$from..$to');
    return [
      DayMetric(
        dayKey: to,
        sleepMins: 466,
        readiness: 78,
        verdict: Verdict.push,
        readinessComponents: const ReadinessComponents(
          status: ReadinessStatus.scored,
          baselineNights: 30,
          flags: [],
          contributors: [
            ReadinessContributor(
              name: 'hrv',
              value: 52,
              center: 52,
              sd: 6,
              effect: ContributorEffect.helping,
            ),
          ],
        ),
      ),
    ];
  }
}

/// The day's recovery summary is not part of these routes; a workout page
/// opened from one falls back to the detail's own hours.
class _NoRecoverySummary implements RecoveryTimeSummaryService {
  @override
  Future<RecoveryTimeSummary> fetchDay(
    String dayKey, {
    int workouts = RecoveryTimeSummaryService.workoutCount,
  }) => Future.error(StateError('recovery summary not served'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadOpenPencilFonts);

  late _StubHealthMetrics healthMetrics;
  late _StubSteps steps;
  late _StubNotes notes;
  late _StubMetrics metrics;
  late _StubNormal normal;

  setUp(() {
    Get.put(setupStateFor(), permanent: true);
    Get.put(ConnectivityState());
    steps = _StubSteps();
    Get.put<StepsService>(steps);
    healthMetrics = _StubHealthMetrics();
    Get.put<HealthMetricsService>(healthMetrics);
    Get.put<SleepService>(_StubSleep());
    notes = _StubNotes();
    Get.put<NotesService>(notes);
    metrics = _StubMetrics();
    Get.put<DailyMetricsService>(metrics);
    Get.put<MetricSeriesService>(
      MetricSeriesService(testServer()),
    );
    Get.put<ActivitiesService>(_StubActivities());
    Get.put<HrZonesService>(resolvedHrZones());
    Get.put<RecoveryTimeSummaryService>(_NoRecoverySummary());
    Get.put(
      TrendsService(
        dailyMetrics: Get.find<DailyMetricsService>(),
        series: Get.find<MetricSeriesService>(),
        sleep: Get.find<SleepService>(),
        activities: Get.find<ActivitiesService>(),
      ),
    );
    Get.put<ProfileService>(_StubProfile());
    normal = _StubNormal();
    Get.put<YourNormalService>(normal);
  });

  tearDown(() {
    resetGetx();
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          ...AppPages.pages.where(
            (page) =>
                page.name == Routes.healthSteps ||
                page.name == Routes.healthFloors ||
                page.name == Routes.healthOnYourFeet ||
                page.name == Routes.healthRegularity ||
                page.name == Routes.healthYourNormal ||
                page.name == Routes.healthVo2Max ||
                page.name == Routes.healthDistance ||
                page.name == Routes.healthRecoveryContributors ||
                page.name == Routes.healthNightVitals,
          ),
          GetPage<void>(
            name: Routes.workoutSummaryPattern,
            page: () => const Text('summary stub'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the steps route opens the page for the day in the query', (
    tester,
  ) async {
    await open(tester);

    Get.toNamed<void>(Routes.steps('2026-11-30'));
    await tester.pumpAndSettle();

    expect(find.byType(StepsView), findsOneWidget);
    final controller = Get.find<StepsController>();
    expect(controller.dayKey.value, '2026-11-30');
    expect(controller.pageState, StepsPageState.hourlyBars);
    expect(controller.total, 7480);
    expect(steps.fetched, ['2026-11-30']);
    expect(metrics.fetched, ['2026-11-30']);
  });

  testWidgets('the floors route opens the page for the day in the query', (
    tester,
  ) async {
    await open(tester);

    Get.toNamed<void>(Routes.floors('2026-11-30'));
    await tester.pumpAndSettle();

    expect(find.byType(FloorsView), findsOneWidget);
    final controller = Get.find<FloorsController>();
    expect(controller.dayKey.value, '2026-11-30');
    expect(controller.pageState, FloorsPageState.loaded);
    expect(controller.total, 12);
    expect(healthMetrics.fetched, ['2026-11-30']);
  });

  testWidgets(
    'the on your feet route opens the page for the day in the query',
    (tester) async {
      await open(tester);

      Get.toNamed<void>(Routes.onYourFeet('2026-11-30'));
      await tester.pumpAndSettle();

      expect(find.byType(OnYourFeetView), findsOneWidget);
      final controller = Get.find<OnYourFeetController>();
      expect(controller.dayKey.value, '2026-11-30');
      expect(controller.pageState, OnYourFeetPageState.loaded);
      expect(controller.onFeetMin, 580);
      expect(healthMetrics.fetched, ['2026-11-30']);
      expect(notes.fetched, ['2026-11-30']);
    },
  );

  testWidgets('the regularity route opens the page for the day in the query', (
    tester,
  ) async {
    await open(tester);

    Get.toNamed<void>(Routes.regularity('2026-11-30'));
    await tester.pumpAndSettle();

    expect(find.byType(RegularityView), findsOneWidget);
    final controller = Get.find<RegularityController>();
    expect(controller.dayKey.value, '2026-11-30');
    expect(controller.index, 84);
    expect(healthMetrics.regularities, ['2026-11-30']);
    expect(notes.fetched, ['2026-11-30']);
  });

  testWidgets('the recovery contributors route opens the day in the query', (
    tester,
  ) async {
    await open(tester);

    Get.toNamed<void>(Routes.recoveryContributors('2026-11-30'));
    await tester.pumpAndSettle();

    expect(find.byType(RecoveryContributorsView), findsOneWidget);
    final controller = Get.find<RecoveryContributorsController>();
    expect(controller.dayKey.value, '2026-11-30');
    expect(controller.readiness, 78);
    expect(controller.rows, hasLength(1));
    expect(metrics.ranges, ['2026-11-24..2026-11-30']);
    expect(notes.fetched, ['2026-11-30']);
    expect(normal.fetched, ['2026-11-30']);
  });

  testWidgets('the night vitals route opens the day in the query', (
    tester,
  ) async {
    await open(tester);

    Get.toNamed<void>(Routes.nightVitals('2026-11-30'));
    await tester.pumpAndSettle();

    expect(find.byType(NightVitalsView), findsOneWidget);
    final controller = Get.find<NightVitalsController>();
    expect(controller.dayKey.value, '2026-11-30');
    expect(controller.hrMin, 47);
    expect(controller.hasNightHr, isTrue);
    expect(notes.fetched, ['2026-11-30']);
  });

  testWidgets('the your normal route opens the page for the day in the query', (
    tester,
  ) async {
    await open(tester);

    Get.toNamed<void>(Routes.yourNormal('2026-11-30'));
    await tester.pumpAndSettle();

    expect(find.byType(YourNormalView), findsOneWidget);
    final controller = Get.find<YourNormalController>();
    expect(controller.dayKey.value, '2026-11-30');
    expect(controller.signalCount, 1);
    expect(normal.fetched, ['2026-11-30']);
  });

  testWidgets('the VO2 max route opens the page for the day in the query', (
    tester,
  ) async {
    await open(tester);

    Get.toNamed<void>(Routes.vo2Max('2026-11-30'));
    await tester.pumpAndSettle();

    expect(find.byType(Vo2MaxView), findsOneWidget);
    final controller = Get.find<Vo2MaxController>();
    expect(controller.dayKey.value, '2026-11-30');
    expect(controller.pageState, Vo2MaxPageState.ready);
    expect(controller.day?.value, 46.4);
    expect(healthMetrics.vo2Fetched, ['2026-11-30']);
    expect(notes.fetched, ['2026-11-30']);
  });

  testWidgets('the distance route opens the page for the day in the query', (
    tester,
  ) async {
    await open(tester);

    Get.toNamed<void>(Routes.distance('2026-11-30'));
    await tester.pumpAndSettle();

    expect(find.byType(DistanceView), findsOneWidget);
    final controller = Get.find<DistanceController>();
    expect(controller.dayKey.value, '2026-11-30');
    expect(controller.pageState, DistancePageState.fromRoute);
    expect(controller.totalKm, 8.4);
    expect(controller.routeActivity?.sportName, 'Outdoor Running');
    expect(healthMetrics.distanceFetched, ['2026-11-30']);
    expect(notes.fetched, ['2026-11-30']);

    await tester.tap(find.text('Outdoor Running'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.workoutSummary('act_01J'));
  });
}
