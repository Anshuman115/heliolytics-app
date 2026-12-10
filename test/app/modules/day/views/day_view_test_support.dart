import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/modules/day/controllers/day_controller.dart';

const String dayToday = '2026-11-30';
const String dayPast = '2026-11-28';

/// 10:00 IST on Monday 30 November 2026.
DateTime dayNow() => DateTime.utc(2026, 11, 30, 4, 30);

final UserProfile dayCompleteProfile = UserProfile(
  birthDate: DateTime.utc(1990, 4, 12),
  sex: UserProfile.male,
);

class _MockDailyMetrics extends Mock implements DailyMetricsService {}

class _MockActivities extends Mock implements ActivitiesService {}

class _MockSeries extends Mock implements MetricSeriesService {}

class _MockProfileStorage extends Mock implements UserProfileStorage {}

class _MockAuthStorage extends Mock implements AuthKeyStorage {}

/// Puts a [DayController] over mock services for one Day Pen state.
class DayViewFixture {
  final _MockDailyMetrics _metrics = _MockDailyMetrics();
  final _MockActivities _activities = _MockActivities();
  final _MockSeries _series = _MockSeries();
  final _MockProfileStorage _profile = _MockProfileStorage();
  final _MockAuthStorage _auth = _MockAuthStorage();

  String _dayKey = dayToday;
  bool _strainSheet = false;

  void loaded({bool strainSheet = false}) {
    _dayKey = dayToday;
    _strainSheet = strainSheet;
    _stub(
      days: _days(dayToday),
      heartRate: _zoneHeartRate(),
      activities: _todayActivities(),
    );
  }

  void pastDay() {
    _dayKey = dayPast;
    _stub(
      days: _days(
        dayPast,
        selectedLoad: 16.2,
        previousLoad: 11.4,
        steps: 9480,
        kcal: 2310,
      ),
      heartRate: _zoneHeartRate(moderate: 66, high: 32),
      activities: _pastActivities(),
    );
  }

  void noActivities() {
    _dayKey = dayToday;
    _stub(days: _days(dayToday), heartRate: _zoneHeartRate());
  }

  void hrMissing() {
    _dayKey = dayToday;
    _stub(days: _days(dayToday), activities: _todayActivities());
  }

  void noTrend() {
    _dayKey = dayToday;
    _stub(
      days: _days(dayToday, selectedLoad: null, previousLoad: null),
      heartRate: _zoneHeartRate(),
      activities: _todayActivities(),
    );
  }

  void needsProfile() {
    _dayKey = dayToday;
    _stub(
      days: _days(dayToday, selectedLoad: null),
      heartRate: _zoneHeartRate(),
      activities: _todayActivities(),
      noProfile: true,
    );
  }

  void error() {
    _dayKey = dayToday;
    when(
      () => _metrics.fetchRange(from: shiftDayKey(_dayKey, -30), to: _dayKey),
    ).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/daily-metrics',
      ),
    );
  }

  void loading() {
    _dayKey = dayToday;
    final pending = Completer<List<DayMetric>>();
    when(
      () => _metrics.fetchRange(from: shiftDayKey(_dayKey, -30), to: _dayKey),
    ).thenAnswer((_) => pending.future);
    when(
      () => _series.fetchHeartRateForDay(_dayKey),
    ).thenAnswer((_) async => const <HeartRateSample>[]);
    when(
      () => _activities.fetchDay(_dayKey),
    ).thenAnswer((_) async => const <ActivityMetric>[]);
    when(
      () => _profile.readProfile(),
    ).thenAnswer((_) async => dayCompleteProfile);
    when(() => _auth.readBattery()).thenAnswer((_) async => 84);
  }

  DayController put() {
    final controller = DayController(
      dayKey: _dayKey,
      metrics: _metrics,
      activities: _activities,
      series: _series,
      profile: _profile,
      auth: _auth,
      now: dayNow,
    );
    Get.put(controller);
    if (_strainSheet) controller.strainSheetOpen.value = true;
    return controller;
  }

  void _stub({
    required List<DayMetric> days,
    List<HeartRateSample> heartRate = const <HeartRateSample>[],
    List<ActivityMetric> activities = const <ActivityMetric>[],
    bool noProfile = false,
  }) {
    when(
      () => _metrics.fetchRange(from: shiftDayKey(_dayKey, -30), to: _dayKey),
    ).thenAnswer((_) async => days);
    when(
      () => _series.fetchHeartRateForDay(_dayKey),
    ).thenAnswer((_) async => heartRate);
    when(
      () => _activities.fetchDay(_dayKey),
    ).thenAnswer((_) async => activities);
    when(
      () => _profile.readProfile(),
    ).thenAnswer((_) async => noProfile ? null : dayCompleteProfile);
    when(() => _auth.readBattery()).thenAnswer((_) async => 84);
  }
}

List<DayMetric> _days(
  String dayKey, {
  double? selectedLoad = 12.4,
  double? previousLoad = 8.9,
  int? steps = 11240,
  int? kcal = 2480,
}) => [
  for (var i = 30; i >= 0; i--)
    DayMetric(
      dayKey: shiftDayKey(dayKey, -i),
      trainingLoad: i == 0 ? selectedLoad : previousLoad,
      steps: i == 0 ? steps : null,
      dayCaloriesKcal: i == 0 ? kcal : null,
    ),
];

List<HeartRateSample> _zoneHeartRate({int moderate = 84, int high = 18}) {
  final start = DateTime.utc(2026, 11, 30, 1, 40);
  return [
    for (var i = 0; i < moderate; i++)
      HeartRateSample(
        dayKey: dayToday,
        sampledAt: start.add(Duration(minutes: i)),
        bpm: 120,
      ),
    for (var i = 0; i < high; i++)
      HeartRateSample(
        dayKey: dayToday,
        sampledAt: start.add(Duration(minutes: moderate + i)),
        bpm: 160,
      ),
  ];
}

ActivityMetric _activity({
  required ActivityKind kind,
  required DateTime startedAt,
  required int durationSec,
  required String sportName,
  required int sportType,
}) => ActivityMetric(
  kind: kind,
  dayKey: dayToday,
  startedAt: startedAt,
  endedAt: startedAt.add(Duration(seconds: durationSec)),
  durationSec: durationSec,
  sportType: sportType,
  sportName: sportName,
  hasDetail: kind == ActivityKind.workout,
);

List<ActivityMetric> _todayActivities() => [
  _activity(
    kind: ActivityKind.workout,
    startedAt: DateTime.utc(2026, 11, 30, 1, 40),
    durationSec: 2538,
    sportName: 'Outdoor Running',
    sportType: 1,
  ),
  _activity(
    kind: ActivityKind.auto,
    startedAt: DateTime.utc(2026, 11, 30, 12, 35),
    durationSec: 2112,
    sportName: 'Walking',
    sportType: 3,
  ),
];

List<ActivityMetric> _pastActivities() => [
  _activity(
    kind: ActivityKind.workout,
    startedAt: DateTime.utc(2026, 11, 28, 3, 50),
    durationSec: 3100,
    sportName: 'Outdoor Running',
    sportType: 1,
  ),
  _activity(
    kind: ActivityKind.auto,
    startedAt: DateTime.utc(2026, 11, 28, 12, 10),
    durationSec: 1685,
    sportName: 'Walking',
    sportType: 3,
  ),
];
