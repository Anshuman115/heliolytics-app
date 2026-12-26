import 'dart:async';


import 'package:dio/dio.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/display_prefs.dart';
import 'package:heliolytics/data/models/distance_day.dart';
import 'package:heliolytics/data/models/number_style.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_plan.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/profile/display_prefs_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/data/services/storage/theme_service.dart';
import 'package:heliolytics/modules/preferences/controllers/preferences_controller.dart';
import '../../../support/haptics_support.dart';
import '../../../support/memory_settings.dart';

class _MockProfile extends Mock implements ProfileService {}

class _MockMetrics extends Mock implements HealthMetricsService {}

class _MockSleep extends Mock implements SleepService {}

class _MockDaily extends Mock implements DailyMetricsService {}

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
  late ConnectivityState connectivity;
  late NumberStyleStorage numberStyle;
  late ThemeService theme;
  late DisplayPrefsService display;

  setUp(() async {
    profile = _MockProfile();
    when(() => profile.showingPhoneCopy).thenReturn(false.obs);
    metrics = _MockMetrics();
    sleep = _MockSleep();
    daily = _MockDaily();
    connectivity = ConnectivityState();
    numberStyle = NumberStyleStorage(testSettings);
    theme = ThemeService(testSettings);
    display = DisplayPrefsService(testSettings);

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
    when(
      () => profile.submitPreferences(
        units: any(named: 'units'),
        timeFormat: any(named: 'timeFormat'),
        weekStart: any(named: 'weekStart'),
      ),
    ).thenAnswer((_) async {});
  });

  PreferencesController newController({
    DateTime Function()? now,
    String Function()? today,
  }) => PreferencesController(
    profile: profile,
    connectivity: connectivity,
    metrics: metrics,
    sleep: sleep,
    daily: daily,
    numberStyle: numberStyle,
    theme: theme,
    display: display,
    now: now ?? () => DateTime(2026, 12, 11, 22, 58),
    today: today ?? () => _day,
  );

  test('only a changed choice is felt, once each', () async {
    final felt = recordHaptics();
    final controller = newController();
    await controller.load();
    expect(felt, isEmpty, reason: 'loaded choices are not taps');

    controller
      ..selectUnits('metric')
      ..selectTimeFormat('24h')
      ..selectWeekStart('monday')
      ..selectUnits('furlongs');
    expect(felt, isEmpty);

    controller
      ..selectUnits('imperial')
      ..selectUnits('imperial')
      ..selectTimeFormat('12h')
      ..selectWeekStart('sunday');
    await pumpEventQueue();
    expect(felt, [selectionTick, selectionTick, selectionTick]);
  });

  test('a choice refused on the saved copy is silent', () async {
    final felt = recordHaptics();
    final controller = newController();
    await controller.load();
    controller.offline.value = true;

    controller.selectUnits('imperial');

    expect(felt, isEmpty);
  });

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

  test('each choice saves the new draft and reports saved', () async {
    final calls = <Map<String, String>>[];
    when(
      () => profile.submitPreferences(
        units: any(named: 'units'),
        timeFormat: any(named: 'timeFormat'),
        weekStart: any(named: 'weekStart'),
      ),
    ).thenAnswer((invocation) async {
      calls.add({
        'units': invocation.namedArguments[#units] as String,
        'timeFormat': invocation.namedArguments[#timeFormat] as String,
        'weekStart': invocation.namedArguments[#weekStart] as String,
      });
    });
    final controller = newController();
    await controller.load();

    controller.selectUnits('imperial');
    await pumpEventQueue();
    expect(controller.pageState, PreferencesPageState.saved);
    expect(calls.last, {
      'units': 'imperial',
      'timeFormat': '24h',
      'weekStart': 'monday',
    });

    controller.selectTimeFormat('12h');
    await pumpEventQueue();
    expect(controller.pageState, PreferencesPageState.saved);
    expect(calls.last, {
      'units': 'imperial',
      'timeFormat': '12h',
      'weekStart': 'monday',
    });

    controller.selectWeekStart('sunday');
    await pumpEventQueue();
    expect(controller.pageState, PreferencesPageState.saved);
    expect(calls.last, {
      'units': 'imperial',
      'timeFormat': '12h',
      'weekStart': 'sunday',
    });
  });

  test('a choice equal to the current value sends nothing', () async {
    final controller = newController();
    await controller.load();

    controller.selectUnits('metric');
    controller.selectTimeFormat('24h');
    controller.selectWeekStart('monday');
    await pumpEventQueue();

    verifyNever(
      () => profile.submitPreferences(
        units: any(named: 'units'),
        timeFormat: any(named: 'timeFormat'),
        weekStart: any(named: 'weekStart'),
      ),
    );
    expect(controller.pageState, PreferencesPageState.weekStart);
  });

  test('rapid choices send the latest draft after the in-flight save', () async {
    final first = Completer<void>();
    final calls = <Map<String, String>>[];
    when(
      () => profile.submitPreferences(
        units: any(named: 'units'),
        timeFormat: any(named: 'timeFormat'),
        weekStart: any(named: 'weekStart'),
      ),
    ).thenAnswer((invocation) {
      calls.add({
        'units': invocation.namedArguments[#units] as String,
        'timeFormat': invocation.namedArguments[#timeFormat] as String,
        'weekStart': invocation.namedArguments[#weekStart] as String,
      });
      if (calls.length == 1) return first.future;
      return Future<void>.value();
    });
    final controller = newController();
    await controller.load();

    controller.selectUnits('imperial');
    controller.selectTimeFormat('12h');
    expect(controller.saving, isTrue);
    expect(calls, [
      {'units': 'imperial', 'timeFormat': '24h', 'weekStart': 'monday'},
    ]);

    first.complete();
    await pumpEventQueue();

    expect(calls, [
      {'units': 'imperial', 'timeFormat': '24h', 'weekStart': 'monday'},
      {'units': 'imperial', 'timeFormat': '12h', 'weekStart': 'monday'},
    ]);
    expect(controller.pageState, PreferencesPageState.saved);
  });

  test('reopening the page shows the saved choice', () async {
    var stored = _details;
    when(() => profile.fetchProfile()).thenAnswer((_) async => stored);
    when(
      () => profile.submitPreferences(
        units: any(named: 'units'),
        timeFormat: any(named: 'timeFormat'),
        weekStart: any(named: 'weekStart'),
      ),
    ).thenAnswer((invocation) async {
      stored = UserProfileDetails(
        units: invocation.namedArguments[#units] as String,
        timeFormat: invocation.namedArguments[#timeFormat] as String,
        weekStart: invocation.namedArguments[#weekStart] as String,
        heightCm: stored.heightCm,
        weightKg: stored.weightKg,
      );
    });
    final first = newController();
    await first.load();
    first.selectUnits('imperial');
    first.selectWeekStart('sunday');
    await pumpEventQueue();
    expect(first.pageState, PreferencesPageState.saved);

    final reopened = newController();
    await reopened.load();

    expect(reopened.pageState, PreferencesPageState.unitsImperial);
    expect(reopened.units.value, 'imperial');
    expect(reopened.weekStart.value, 'sunday');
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

  test('a saved choice reaches the shared display preferences', () async {
    final controller = newController();
    await controller.load();

    controller.selectUnits('imperial');
    controller.selectTimeFormat('12h');
    controller.selectWeekStart('sunday');
    await pumpEventQueue();

    expect(display.imperial, isTrue);
    expect(display.hour24.value, isFalse);
    expect(display.weekStart.value, WeekStart.sunday);
  });

  test('a failed save leaves the shared display preferences as they were', () async {
    when(
      () => profile.submitPreferences(
        units: any(named: 'units'),
        timeFormat: any(named: 'timeFormat'),
        weekStart: any(named: 'weekStart'),
      ),
    ).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/profile',
      ),
    );
    final controller = newController();
    await controller.load();

    controller.selectUnits('imperial');
    await pumpEventQueue();

    expect(controller.pageState, PreferencesPageState.saveFailed);
    expect(display.imperial, isFalse);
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
    await pumpEventQueue();

    expect(controller.pageState, PreferencesPageState.saveFailed);
    expect(controller.units.value, 'imperial');
    expect(controller.saveStatus.value, PreferencesSaveStatus.failed);

    await controller.retry();

    expect(controller.pageState, PreferencesPageState.saved);
    expect(attempts, 2);
  });

  test('tapping the saved chip again clears the report and sends nothing', () async {
    final controller = newController();
    await controller.load();
    controller.selectUnits('imperial');
    await pumpEventQueue();
    expect(controller.pageState, PreferencesPageState.saved);
    clearInteractions(profile);

    controller.selectUnits('imperial');
    await pumpEventQueue();

    expect(controller.pageState, PreferencesPageState.unitsImperial);
    verifyNever(
      () => profile.submitPreferences(
        units: any(named: 'units'),
        timeFormat: any(named: 'timeFormat'),
        weekStart: any(named: 'weekStart'),
      ),
    );
  });

  test('a failed profile read shows no choices and blocks Save', () async {
    when(() => profile.fetchProfile()).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/profile',
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.loadStatus.value, LoadStatus.failed);
    expect(controller.pageState, PreferencesPageState.loadFailed);
    expect(controller.canSave, isFalse);
    await controller.save();
    verifyNever(
      () => profile.submitPreferences(
        units: any(named: 'units'),
        timeFormat: any(named: 'timeFormat'),
        weekStart: any(named: 'weekStart'),
      ),
    );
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

  group('offline and failed reads', () {
    test('a saved copy loads as offline and blocks Save', () async {
      connectivity.markSavedCopy(DateTime.utc(2026, 12, 11, 5, 49));
      final controller = newController();

      await controller.load();

      expect(controller.loadStatus.value, LoadStatus.ready);
      expect(controller.offline.value, isTrue);
      expect(controller.pageState, PreferencesPageState.offline);
      expect(controller.unitsPreview, '178 cm · 72 kg · 4.2 km');
      expect(controller.canSave, isFalse);

      await controller.save();

      verifyNever(
        () => profile.submitPreferences(
          units: any(named: 'units'),
          timeFormat: any(named: 'timeFormat'),
          weekStart: any(named: 'weekStart'),
        ),
      );
    });

    test('the phone profile is a failed load, not a saved copy', () async {
      when(() => profile.showingPhoneCopy).thenReturn(true.obs);
      connectivity.markPhoneCopy();
      final controller = newController();

      await controller.load();

      expect(controller.loadStatus.value, LoadStatus.failed);
      expect(controller.offline.value, isFalse);
      expect(controller.pageState, PreferencesPageState.loadFailed);
      expect(controller.canSave, isFalse);
    });

    test('a read from the server is not offline', () async {
      final controller = newController();

      await controller.load();

      expect(controller.offline.value, isFalse);
      expect(controller.pageState, PreferencesPageState.unitsMetric);
      expect(controller.canSave, isTrue);
    });

    for (final failure in <String, Object>{
      'a 404': const ApiException(
        type: ApiFailureType.notFound,
        path: '/api/profile',
        statusCode: 404,
      ),
      'a 405': const ApiException(
        type: ApiFailureType.clientError,
        path: '/api/profile',
        statusCode: 405,
      ),
      'a network failure with no saved copy': DioException.connectionError(
        requestOptions: RequestOptions(path: '/api/profile'),
        reason: 'offline',
      ),
    }.entries) {
      test('${failure.key} is a failed load, never a fallback', () async {
        when(() => profile.fetchProfile()).thenThrow(failure.value);
        final controller = newController();

        await controller.load();

        expect(controller.loadStatus.value, LoadStatus.failed);
        expect(controller.offline.value, isFalse);
        expect(controller.pageState, PreferencesPageState.loadFailed);
      });
    }

    test('Try again after a failure loads the choices', () async {
      when(() => profile.fetchProfile()).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/profile',
        ),
      );
      final controller = newController();
      await controller.load();
      expect(controller.pageState, PreferencesPageState.loadFailed);

      when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
      await controller.load();

      expect(controller.pageState, PreferencesPageState.unitsMetric);
      expect(controller.canSave, isTrue);
    });

    test('Retry from the saved copy loads the served choices', () async {
      connectivity.markSavedCopy(DateTime.utc(2026, 12, 11, 5, 49));
      final controller = newController();
      await controller.load();
      expect(controller.pageState, PreferencesPageState.offline);

      when(() => profile.fetchProfile()).thenAnswer((_) async {
        connectivity.markNetworkReply();
        return const UserProfileDetails(units: 'imperial');
      });
      await controller.load();

      expect(controller.offline.value, isFalse);
      expect(controller.units.value, 'imperial');
      expect(controller.pageState, PreferencesPageState.unitsImperial);
    });

    test('a stale reply does not replace a newer one', () async {
      final first = Completer<UserProfileDetails>();
      final second = Completer<UserProfileDetails>();
      final replies = [first, second];
      when(
        () => profile.fetchProfile(),
      ).thenAnswer((_) => replies.removeAt(0).future);
      final controller = newController();

      final older = controller.load();
      final newer = controller.load();
      second.complete(const UserProfileDetails(units: 'imperial'));
      await newer;
      connectivity.markSavedCopy(DateTime.utc(2026, 12, 11, 5, 49));
      first.complete(const UserProfileDetails(units: 'metric'));
      await older;

      expect(controller.units.value, 'imperial');
      expect(controller.offline.value, isFalse);
      expect(controller.pageState, PreferencesPageState.unitsImperial);
    });

    test('a stale failure does not replace a newer reply', () async {
      final first = Completer<UserProfileDetails>();
      final second = Completer<UserProfileDetails>();
      final replies = [first, second];
      when(
        () => profile.fetchProfile(),
      ).thenAnswer((_) => replies.removeAt(0).future);
      final controller = newController();

      final older = controller.load();
      final newer = controller.load();
      second.complete(_details);
      await newer;
      first.completeError(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/profile',
        ),
      );
      await older;

      expect(controller.pageState, PreferencesPageState.unitsMetric);
    });
  });
}
