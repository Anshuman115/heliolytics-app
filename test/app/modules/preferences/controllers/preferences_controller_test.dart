import 'dart:async';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/distance_day.dart';
import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/app/data/services/storage/theme_service.dart';
import 'package:heliolytics/app/modules/preferences/controllers/preferences_controller.dart';

class _MockProfile extends Mock implements ProfileService {}

class _MockMetrics extends Mock implements HealthMetricsService {}

class _MockSleep extends Mock implements SleepService {}

class _MockDaily extends Mock implements DailyMetricsService {}

class _MemoryKeyStore implements AuthKeyStore {
  final values = <String, String>{};

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> delete(String key) async => values.remove(key);
}

const String _day = '2026-11-30';

const _details = UserProfileDetails(
  units: 'metric',
  timeFormat: '24h',
  weekStart: 'monday',
  heightCm: 178,
  weightKg: 72,
);

const _plan = SleepPlan(wakeWeekday: '06:44', wakeWeekend: '08:30');

void main() {
  late _MockProfile profile;
  late _MockMetrics metrics;
  late _MockSleep sleep;
  late _MockDaily daily;
  late NumberStyleStorage numberStyle;
  late ThemeService theme;

  setUp(() async {
    profile = _MockProfile();
    metrics = _MockMetrics();
    sleep = _MockSleep();
    daily = _MockDaily();
    final store = _MemoryKeyStore();
    numberStyle = await NumberStyleStorage(store).init();
    theme = await ThemeService(store).init();

    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    when(
      () => metrics.fetchDistance(any()),
    ).thenAnswer((_) async => const DistanceDay(dayKey: _day, totalM: 4200));
    when(() => sleep.fetchPlan()).thenAnswer((_) async => _plan);
    when(
      () => daily.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async => const <DayMetric>[]);
  });

  PreferencesController newController({
    DateTime Function()? now,
    String Function()? today,
  }) => PreferencesController(
    profile: profile,
    metrics: metrics,
    sleep: sleep,
    daily: daily,
    numberStyle: numberStyle,
    theme: theme,
    now: now ?? () => DateTime(2026, 12, 11, 22, 58),
    today: today ?? () => _day,
  );

  test('starts in loading while the profile is read', () async {
    final pending = Completer<UserProfileDetails>();
    when(() => profile.fetchProfile()).thenAnswer((_) => pending.future);
    final controller = newController();

    final load = controller.load();
    expect(controller.pageState, PreferencesPageState.loading);
    expect(controller.canSave, isFalse);

    pending.complete(_details);
    await load;
  });

  test('a served profile draws the metric units state', () async {
    final controller = newController();

    await controller.load();

    expect(controller.loadStatus.value, LoadStatus.ready);
    expect(controller.pageState, PreferencesPageState.unitsMetric);
    expect(controller.unitsSummaryLine, 'cm · kg · km');
    expect(controller.unitsPreview, '178 cm · 72 kg · 4.2 km');
  });

  test('the imperial chip draws the imperial preview', () async {
    final controller = newController();
    await controller.load();

    controller.selectUnits('imperial');

    expect(controller.pageState, PreferencesPageState.unitsImperial);
    expect(controller.unitsSummaryLine, 'ft · lb · mi');
    expect(controller.unitsPreview, '5′10″ · 159 lb · 2.6 mi');
  });

  test('the time chips draw the phone clock in the draft format', () async {
    final controller = newController();
    await controller.load();

    expect(controller.clockPreview, '22:58');
    expect(controller.wakePreview, '06:44');

    controller.selectTimeFormat('12h');

    expect(controller.pageState, PreferencesPageState.timeFormat);
    expect(controller.clockPreview, '10:58 pm');
    expect(controller.wakePreview, '6:44 am');
  });

  test('the week start chip draws the week state', () async {
    final controller = newController();
    await controller.load();

    controller.selectWeekStart('sunday');

    expect(controller.pageState, PreferencesPageState.weekStart);
    expect(controller.weekStart.value, 'sunday');
  });

  test('an unknown chip value changes nothing', () async {
    final controller = newController();
    await controller.load();

    controller.selectUnits('stone');

    expect(controller.units.value, 'metric');
    expect(controller.pageState, PreferencesPageState.unitsMetric);
  });

  test('a save sends the draft and reports saved', () async {
    when(
      () => profile.submitPreferences(
        units: any(named: 'units'),
        timeFormat: any(named: 'timeFormat'),
        weekStart: any(named: 'weekStart'),
      ),
    ).thenAnswer((_) async {});
    final controller = newController();
    await controller.load();
    controller.selectUnits('imperial');
    controller.selectWeekStart('sunday');

    await controller.save();

    expect(controller.pageState, PreferencesPageState.saved);
    verify(
      () => profile.submitPreferences(
        units: 'imperial',
        timeFormat: '24h',
        weekStart: 'sunday',
      ),
    ).called(1);
  });

  test('a save in flight blocks a second save', () async {
    final pending = Completer<void>();
    when(
      () => profile.submitPreferences(
        units: any(named: 'units'),
        timeFormat: any(named: 'timeFormat'),
        weekStart: any(named: 'weekStart'),
      ),
    ).thenAnswer((_) => pending.future);
    final controller = newController();
    await controller.load();

    final save = controller.save();
    expect(controller.saving, isTrue);
    expect(controller.canSave, isFalse);

    pending.complete();
    await save;
    expect(controller.saving, isFalse);
    expect(controller.pageState, PreferencesPageState.saved);
  });

  test('a failed save keeps the draft and Retry sends it again', () async {
    var attempts = 0;
    when(
      () => profile.submitPreferences(
        units: any(named: 'units'),
        timeFormat: any(named: 'timeFormat'),
        weekStart: any(named: 'weekStart'),
      ),
    ).thenAnswer((_) async {
      attempts++;
      if (attempts == 1) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/profile',
        );
      }
    });
    final controller = newController();
    await controller.load();
    controller.selectUnits('imperial');

    await controller.save();

    expect(controller.pageState, PreferencesPageState.saveFailed);
    expect(controller.units.value, 'imperial');
    expect(controller.saveStatus.value, PreferencesSaveStatus.failed);

    await controller.retry();

    expect(controller.pageState, PreferencesPageState.saved);
    expect(attempts, 2);
  });

  test('a new chip tap clears the saved report', () async {
    when(
      () => profile.submitPreferences(
        units: any(named: 'units'),
        timeFormat: any(named: 'timeFormat'),
        weekStart: any(named: 'weekStart'),
      ),
    ).thenAnswer((_) async {});
    final controller = newController();
    await controller.load();
    controller.selectUnits('imperial');
    await controller.save();
    expect(controller.pageState, PreferencesPageState.saved);

    controller.selectUnits('metric');

    expect(controller.pageState, PreferencesPageState.unitsMetric);
  });

  test('a failed profile read keeps the default draft', () async {
    when(() => profile.fetchProfile()).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/profile',
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.loadStatus.value, LoadStatus.failed);
    expect(controller.units.value, 'metric');
    expect(controller.timeFormat.value, '24h');
    expect(controller.weekStart.value, 'monday');
    expect(controller.pageState, PreferencesPageState.unitsMetric);
  });

  test('unknown served values fall back to the defaults', () async {
    when(() => profile.fetchProfile()).thenAnswer(
      (_) async => const UserProfileDetails(
        units: 'stone',
        timeFormat: 'bbc',
        weekStart: 'friday',
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.units.value, 'metric');
    expect(controller.timeFormat.value, '24h');
    expect(controller.weekStart.value, 'monday');
  });

  test('a failed distance leaves the distance out of the preview', () async {
    when(() => metrics.fetchDistance(any())).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/distance',
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.loadStatus.value, LoadStatus.ready);
    expect(controller.unitsPreview, '178 cm · 72 kg');
  });

  test('a failed plan leaves the wake time as a dash', () async {
    when(() => sleep.fetchPlan()).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/sleep-plan',
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.wakePreview, '—');
  });

  test('a weekend day reads the weekend wake time', () async {
    final controller = newController(today: () => '2026-12-05');

    await controller.load();
    controller.selectTimeFormat('12h');

    expect(controller.wakePreview, '8:30 am');
  });

  test('the week strip runs from the draft start and marks today', () async {
    final controller = newController(today: () => '2026-12-13');
    await controller.load();
    controller.selectWeekStart('sunday');

    expect(controller.weekDayKeys.first, '2026-12-13');
    expect(controller.weekDayKeys.last, '2026-12-19');
    expect(controller.weekTodayIndex, 0);

    controller.selectWeekStart('monday');

    expect(controller.weekDayKeys.first, '2026-12-07');
    expect(controller.weekTodayIndex, 6);
  });

  test('a served band fills the strip dot for its day', () async {
    when(
      () => daily.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer(
      (_) async => const [
        DayMetric(dayKey: '2026-12-13', readinessBand: ReadinessBand.good),
      ],
    );
    final controller = newController(today: () => '2026-12-13');
    await controller.load();
    controller.selectWeekStart('sunday');

    expect(controller.bandFor('2026-12-13'), ReadinessBand.good);
    expect(controller.bandFor('2026-12-14'), isNull);
  });

  test('the appearance summary reads the phone storages', () async {
    await numberStyle.setStyle(NumberStyle.dots);
    await theme.setMode(ThemeMode.dark);
    final controller = newController();

    await controller.load();

    expect(controller.numberStyle, NumberStyle.dots);
    expect(controller.themeMode, ThemeMode.dark);
  });
}
