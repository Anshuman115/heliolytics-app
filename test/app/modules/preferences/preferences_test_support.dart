import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/distance_day.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/app/data/services/storage/theme_service.dart';
import 'package:heliolytics/app/modules/preferences/controllers/preferences_controller.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockProfile extends Mock
    with _ServiceLifecycle
    implements ProfileService {}

class _MockMetrics extends Mock
    with _ServiceLifecycle
    implements HealthMetricsService {}

class _MockDaily extends Mock
    with _ServiceLifecycle
    implements DailyMetricsService {}

class _MockSleep extends Mock with _ServiceLifecycle implements SleepService {}

class _MemoryStore implements AuthKeyStore {
  final values = <String, String>{};

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> delete(String key) async => values.remove(key);
}

const UserProfileDetails metricProfile = UserProfileDetails(
  units: 'metric',
  timeFormat: '24h',
  weekStart: 'monday',
  heightCm: 178,
  weightKg: 72,
);

const UserProfileDetails imperialProfile = UserProfileDetails(
  units: 'imperial',
  timeFormat: '24h',
  weekStart: 'monday',
  heightCm: 178,
  weightKg: 72,
);

/// The fixtures that start on Friday 11 December 2026, at 22:58.
const String prefDay = '2026-12-11';

/// The week-start frame is captured on a Sunday, so the strip's first day is
/// today.
const String prefSunday = '2026-12-13';

/// Registers the Preferences services and controller over mocks.
class PreferencesFixture {
  PreferencesFixture._({
    required this.profile,
    required this.metrics,
    required this.daily,
    required this.sleep,
    required this.numberStyle,
    required this.theme,
    required this.day,
    required this.section,
    required this.saveStatus,
    required this.connectivity,
  });

  final ProfileService profile;
  final HealthMetricsService metrics;
  final DailyMetricsService daily;
  final SleepService sleep;
  final NumberStyleStorage numberStyle;
  final ThemeService theme;
  final String day;
  final PreferencesSection? section;
  final PreferencesSaveStatus? saveStatus;
  final ConnectivityState connectivity;

  static PreferencesFixture _base({
    UserProfileDetails details = metricProfile,
    String day = prefDay,
    PreferencesSection? section,
    PreferencesSaveStatus? saveStatus,
    List<DayMetric> week = const [],
    bool pendingProfile = false,
    bool failingProfile = false,
    bool savedCopy = false,
    bool phoneCopy = false,
  }) {
    final connectivity = ConnectivityState();
    if (savedCopy) {
      connectivity.markSavedCopy(DateTime.utc(2026, 12, 11, 5, 49));
    }
    final profile = _MockProfile();
    when(() => profile.showingPhoneCopy).thenReturn(phoneCopy.obs);
    when(() => profile.fetchProfile()).thenAnswer((_) {
      if (pendingProfile) return Completer<UserProfileDetails>().future;
      if (failingProfile) {
        return Future.error(
          const ApiException(
            type: ApiFailureType.serverError,
            path: ProfileService.profilePath,
          ),
        );
      }
      return Future.value(details);
    });
    when(
      () => profile.submitPreferences(
        units: any(named: 'units'),
        timeFormat: any(named: 'timeFormat'),
        weekStart: any(named: 'weekStart'),
      ),
    ).thenAnswer((_) async {});
    final metrics = _MockMetrics();
    when(
      () => metrics.fetchDistance(any()),
    ).thenAnswer((_) async => const DistanceDay(dayKey: prefDay, totalM: 4200));
    final daily = _MockDaily();
    when(
      () => daily.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async => week);
    final sleep = _MockSleep();
    when(
      () => sleep.fetchPlan(),
    ).thenAnswer((_) async => const SleepPlan(wakeWeekday: '06:44'));
    return PreferencesFixture._(
      profile: profile,
      metrics: metrics,
      daily: daily,
      sleep: sleep,
      numberStyle: NumberStyleStorage(_MemoryStore()),
      theme: ThemeService(_MemoryStore()),
      day: day,
      section: section,
      saveStatus: saveStatus,
      connectivity: connectivity,
    );
  }

  factory PreferencesFixture.unitsMetric() => _base();

  factory PreferencesFixture.unitsImperial() => _base(details: imperialProfile);

  factory PreferencesFixture.time() => _base(
    details: const UserProfileDetails(
      units: 'metric',
      timeFormat: '12h',
      weekStart: 'monday',
      heightCm: 178,
      weightKg: 72,
    ),
    section: PreferencesSection.timeFormat,
  );

  factory PreferencesFixture.week() => _base(
    details: const UserProfileDetails(
      units: 'metric',
      timeFormat: '24h',
      weekStart: 'sunday',
      heightCm: 178,
      weightKg: 72,
    ),
    day: prefSunday,
    section: PreferencesSection.weekStart,
    week: const [
      DayMetric(dayKey: prefSunday, readinessBand: ReadinessBand.good),
    ],
  );

  factory PreferencesFixture.saved() => _base(
    details: const UserProfileDetails(
      units: 'imperial',
      timeFormat: '12h',
      weekStart: 'sunday',
      heightCm: 178,
      weightKg: 72,
    ),
    saveStatus: PreferencesSaveStatus.saved,
  );

  factory PreferencesFixture.saveFailed() => _base(
    details: const UserProfileDetails(
      units: 'imperial',
      timeFormat: '12h',
      weekStart: 'sunday',
      heightCm: 178,
      weightKg: 72,
    ),
    saveStatus: PreferencesSaveStatus.failed,
  );

  factory PreferencesFixture.loading() => _base(pendingProfile: true);

  /// The served choices are the saved copy: the phone could not reach the
  /// server.
  factory PreferencesFixture.offline() => _base(savedCopy: true);

  /// The profile read failed.
  factory PreferencesFixture.loadFailed() => _base(failingProfile: true);

  /// The read answered with the phone profile, which holds no choices.
  factory PreferencesFixture.phoneCopy() => _base(phoneCopy: true);

  /// Puts the services and starts the controller, as the route binding does.
  PreferencesController put() {
    Get.put<ProfileService>(profile, permanent: true);
    Get.put<HealthMetricsService>(metrics, permanent: true);
    Get.put<DailyMetricsService>(daily, permanent: true);
    Get.put<SleepService>(sleep, permanent: true);
    Get.put<NumberStyleStorage>(numberStyle, permanent: true);
    Get.put<ThemeService>(theme, permanent: true);
    final controller = Get.put<PreferencesController>(
      PreferencesController(
        profile: profile,
        connectivity: connectivity,
        metrics: metrics,
        daily: daily,
        sleep: sleep,
        numberStyle: numberStyle,
        theme: theme,
        now: () => DateTime(2026, 12, 11, 22, 58),
        today: () => day,
      ),
    );
    if (section != null) controller.section.value = section!;
    if (saveStatus != null) controller.saveStatus.value = saveStatus!;
    return controller;
  }
}
