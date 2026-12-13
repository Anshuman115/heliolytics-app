// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/active_minutes_day.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/models/floors_day.dart';
import 'package:heliolytics/app/data/models/heart_points_day.dart';
import 'package:heliolytics/app/data/models/on_your_feet_day.dart';
import 'package:heliolytics/app/data/models/night_vitals.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/models/vo2_max_day.dart';
import 'package:heliolytics/app/data/models/distance_day.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/energy_service.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/steps_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/active_minutes_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/energy_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/floors_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/heart_points_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/night_vitals_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/on_your_feet_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/recovery_contributors_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/regularity_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/steps_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/distance_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/vo2_max_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/your_normal_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/active_minutes_view.dart';
import 'package:heliolytics/app/modules/health_metrics/views/energy_view.dart';
import 'package:heliolytics/app/modules/health_metrics/views/floors_view.dart';
import 'package:heliolytics/app/modules/health_metrics/views/heart_points_view.dart';
import 'package:heliolytics/app/modules/health_metrics/views/night_vitals_view.dart';
import 'package:heliolytics/app/modules/health_metrics/views/on_your_feet_view.dart';
import 'package:heliolytics/app/modules/health_metrics/views/recovery_contributors_view.dart';
import 'package:heliolytics/app/modules/health_metrics/views/regularity_view.dart';
import 'package:heliolytics/app/modules/health_metrics/views/steps_view.dart';
import 'package:heliolytics/app/modules/health_metrics/views/distance_view.dart';
import 'package:heliolytics/app/modules/health_metrics/views/vo2_max_view.dart';
import 'package:heliolytics/app/modules/health_metrics/views/your_normal_view.dart';
import 'package:heliolytics/app/modules/activity/views/activity_view.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';

import '../../support/getx_test_helpers.dart';

/// The energy route as GetX sees it: a real service, with the read stubbed.
class _StubEnergy extends EnergyService {
  _StubEnergy() : super(ApiConfigStorage(_MemoryStore()));

  final List<String> fetched = [];

  @override
  Future<EnergyDay> fetchDay(String dayKey) async {
    fetched.add(dayKey);
    return EnergyDay(dayKey: dayKey, now: 62);
  }
}

class _StubSteps extends StepsService {
  _StubSteps() : super(ApiConfigStorage(_MemoryStore()));

  final List<String> fetched = [];

  @override
  Future<StepsDay> fetchDay(String dayKey) async {
    fetched.add(dayKey);
    return StepsDay(dayKey: dayKey, goal: 10000, usualByNow: 6100);
  }
}

class _StubHealthMetrics extends HealthMetricsService {
  _StubHealthMetrics() : super(ApiConfigStorage(_MemoryStore()));

  final List<String> fetched = [];
  final List<String> heartFetched = [];
  final List<String> activeFetched = [];
  final List<String> regularities = [];
  final List<String> vo2Fetched = [];
  final List<String> distanceFetched = [];

  @override
  Future<HeartPointsDay> fetchHeartPoints(String dayKey) async {
    heartFetched.add(dayKey);
    return HeartPointsDay(dayKey: dayKey, points: 12, total7: 86, aim: 100);
  }

  @override
  Future<ActiveMinutesDay> fetchActiveMinutes(String dayKey) async {
    activeFetched.add(dayKey);
    return ActiveMinutesDay(
      dayKey: dayKey,
      moderate: 12,
      vigorous: 10,
      total7: 118,
      aim: 150,
    );
  }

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
      value: 46.4,
      unit: 'ml/kg/min',
      band: const Vo2MaxBand(label: 'Good', low: 42, high: 47),
      fitnessAgeYears: 34,
    );
  }

  @override
  Future<DistanceDay> fetchDistance(String dayKey) async {
    distanceFetched.add(dayKey);
    return DistanceDay(
      dayKey: dayKey,
      totalM: 7340,
      strideM: 0.72,
      routeIds: const ['act_01J'],
      hourly: const [DistanceHour(hour: 7, routeM: 5120, stepM: 340)],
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
        ApiConfigStorage(_MemoryStore()),
        phone: UserProfileStorage(_MemoryStore()),
      );

  @override
  Future<UserProfileDetails> fetchProfile() async => UserProfileDetails(
    birthDate: DateTime.utc(1990, 4, 12),
    sex: 'male',
    heightCm: 178,
  );
}

class _StubActivities extends ActivitiesService {
  _StubActivities() : super(ApiConfigStorage(_MemoryStore()));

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
  _StubNormal() : super(ApiConfigStorage(_MemoryStore()));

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
  _StubSleep() : super(ApiConfigStorage(_MemoryStore()));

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
  _StubNotes() : super(ApiConfigStorage(_MemoryStore()));

  final List<String> fetched = [];

  @override
  Future<DayNotes> fetchDay(String dayKey) async {
    fetched.add(dayKey);
    return DayNotes(dayKey: dayKey);
  }
}

class _StubMetrics extends DailyMetricsService {
  _StubMetrics() : super(ApiConfigStorage(_MemoryStore()));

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

class _MemoryStore implements AuthKeyStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);
}

Future<void> _loadAppFonts() async {
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    if (!const {'Space Grotesk', 'Caveat', 'Space Mono'}.contains(family)) {
      continue;
    }
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_loadAppFonts);

  late ProviderContainer container;
  late _StubEnergy energy;
  late _StubHealthMetrics healthMetrics;
  late _StubSteps steps;
  late _StubNotes notes;
  late _StubMetrics metrics;
  late _StubNormal normal;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        authKeyStatusProvider.overrideWith((ref) async => true),
        onboardingProvider.overrideWith(_Onboarded.new),
      ],
    );
    Get.put(SetupStateService(container), permanent: true);
    Get.put(ConnectivityState());
    energy = _StubEnergy();
    Get.put<EnergyService>(energy);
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
      MetricSeriesService(ApiConfigStorage(_MemoryStore())),
    );
    Get.put<ActivitiesService>(_StubActivities());
    Get.put<ProfileService>(_StubProfile());
    normal = _StubNormal();
    Get.put<YourNormalService>(normal);
  });

  tearDown(() {
    resetGetx();
    container.dispose();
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
                page.name == Routes.healthEnergy ||
                page.name == Routes.healthSteps ||
                page.name == Routes.healthHeartPoints ||
                page.name == Routes.healthActiveMinutes ||
                page.name == Routes.healthFloors ||
                page.name == Routes.healthOnYourFeet ||
                page.name == Routes.healthRegularity ||
                page.name == Routes.healthYourNormal ||
                page.name == Routes.healthVo2Max ||
                page.name == Routes.healthDistance ||
                page.name == Routes.activityDayPattern ||
                page.name == Routes.healthRecoveryContributors ||
                page.name == Routes.healthNightVitals,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the energy route opens the page for the day in the query', (
    tester,
  ) async {
    await open(tester);

    Get.toNamed<void>(Routes.energy('2026-11-30'));
    await tester.pumpAndSettle();

    expect(find.byType(EnergyView), findsOneWidget);
    final controller = Get.find<EnergyController>();
    expect(controller.dayKey.value, '2026-11-30');
    expect(controller.pageState, EnergyPageState.dayCurve);
    expect(energy.fetched, ['2026-11-30']);
    expect(notes.fetched, ['2026-11-30']);
  });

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

  testWidgets(
    'the heart points route opens the page for the day in the query',
    (tester) async {
      await open(tester);

      Get.toNamed<void>(Routes.heartPoints('2026-11-30'));
      await tester.pumpAndSettle();

      expect(find.byType(HeartPointsView), findsOneWidget);
      final controller = Get.find<HeartPointsController>();
      expect(controller.dayKey.value, '2026-11-30');
      expect(controller.pageState, HeartPointsPageState.sevenDayTotal);
      expect(controller.total7, 86);
      expect(healthMetrics.heartFetched, ['2026-11-30']);
      expect(notes.fetched, ['2026-11-30']);
    },
  );

  testWidgets('the active minutes route opens the page for the day in the '
      'query', (tester) async {
    await open(tester);

    Get.toNamed<void>(Routes.activeMinutes('2026-11-30'));
    await tester.pumpAndSettle();

    expect(find.byType(ActiveMinutesView), findsOneWidget);
    final controller = Get.find<ActiveMinutesController>();
    expect(controller.dayKey.value, '2026-11-30');
    expect(controller.pageState, ActiveMinutesPageState.weekVs150);
    expect(controller.total7, 118);
    expect(healthMetrics.activeFetched, ['2026-11-30']);
    expect(notes.fetched, ['2026-11-30']);
  });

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
    expect(controller.pageState, Vo2MaxPageState.value);
    expect(controller.value, 46.4);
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
    expect(controller.totalKm, 7.3);
    expect(controller.routeActivity?.sportName, 'Outdoor Running');
    expect(healthMetrics.distanceFetched, ['2026-11-30']);
    expect(notes.fetched, ['2026-11-30']);

    await tester.tap(find.text('Outdoor Running'));
    await tester.pumpAndSettle();

    expect(find.byType(ActivityView), findsOneWidget);
  });
}
