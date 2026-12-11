// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/app/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/app/modules/night/views/night_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';

class _MemoryStore implements AuthKeyStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _StubMetrics extends DailyMetricsService {
  _StubMetrics() : super(ApiConfigStorage(_MemoryStore()));

  final List<String> ranges = [];

  @override
  Future<List<DayMetric>> fetchRange({
    required String from,
    required String to,
  }) async {
    ranges.add('$from..$to');
    return const [];
  }
}

class _StubSeries extends MetricSeriesService {
  _StubSeries() : super(ApiConfigStorage(_MemoryStore()));

  @override
  Future<List<HealthSample>> fetchSeriesForDay(String dayKey) async =>
      const [];
}

class _StubSleep extends SleepService {
  _StubSleep({this.session}) : super(ApiConfigStorage(_MemoryStore()));

  final SleepSession? session;
  final List<String> fetched = [];

  @override
  Future<SleepDay?> fetchDay(String dayKey) async {
    fetched.add(dayKey);
    return session == null
        ? SleepDay(dayKey: dayKey)
        : SleepDay(dayKey: dayKey, main: session);
  }
}

class _StubActivities extends ActivitiesService {
  _StubActivities() : super(ApiConfigStorage(_MemoryStore()));

  @override
  Future<List<ActivityMetric>> fetchDay(String dayKey) async => const [];
}

class _StubNotes extends NotesService {
  _StubNotes() : super(ApiConfigStorage(_MemoryStore()));

  @override
  Future<DayNotes> fetchDay(String dayKey) async => DayNotes(dayKey: dayKey);
}

SleepSession _night() => SleepSession(
  startedAt: DateTime.utc(2026, 11, 30, 17, 28),
  endedAt: DateTime.utc(2026, 12, 1, 1, 14),
  score: 86,
  totalMins: 466,
  deepMins: 98,
  remMins: 112,
  lightMins: 231,
  wakeMins: 25,
  stagesTruncated: false,
  wakes: 2,
  stages: [
    SleepStagePoint(
      start: DateTime.utc(2026, 11, 30, 17, 28),
      end: DateTime.utc(2026, 12, 1, 1, 14),
      type: 4,
    ),
  ],
);

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;
  late _StubSleep sleep;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        authKeyStatusProvider.overrideWith((ref) async => true),
        onboardingProvider.overrideWith(_Onboarded.new),
      ],
    );
    Get.put(SetupStateService(container), permanent: true);
    Get.put<DailyMetricsService>(_StubMetrics());
    Get.put<MetricSeriesService>(_StubSeries());
    sleep = _StubSleep(session: _night());
    Get.put<SleepService>(sleep);
    Get.put<ActivitiesService>(_StubActivities());
    Get.put<NotesService>(_StubNotes());
  });

  tearDown(() {
    resetGetx();
    container.dispose();
  });

  testWidgets('the night route opens the page for the day in the path', (
    tester,
  ) async {
    final night = AppPages.pages.firstWhere(
      (page) => page.name == Routes.nightPattern,
    );
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          night,
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.night('2026-11-30'));
    await tester.pumpAndSettle();

    expect(find.byType(NightView), findsOneWidget);
    final controller = Get.find<NightController>();
    expect(controller.dayKey, '2026-11-30');
    expect(controller.pageState, NightPageState.goodNight);
    expect(sleep.fetched, ['2026-11-30']);
  });
}
