import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/models/workout_suggestion.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/modules/day/controllers/day_controller.dart';

import '../../../support/sync_runs_mock.dart';

const String dayToday = '2026-11-30';
const String dayPast = '2026-11-28';

/// 10:00 IST on Monday 30 November 2026.
DateTime dayNow() => DateTime.utc(2026, 11, 30, 4, 30);

final UserProfile dayCompleteProfile = UserProfile(
  birthDate: DateTime.utc(1990, 4, 12),
  sex: UserProfile.male,
);

class _MockDailyMetrics extends Mock implements DailyMetricsService {}

class _MockActivities extends Mock implements ActivitiesService {
  _MockActivities() {
    when(() => changes).thenAnswer((_) => const Stream<String>.empty());
    when(
      () => fetchSuggestions(),
    ).thenAnswer((_) async => const <WorkoutSuggestion>[]);
  }
}

class _MockSeries extends Mock implements MetricSeriesService {}

class _MockProfileService extends Mock implements ProfileService {}

class _MockAuthStorage extends Mock implements AuthKeyStorage {}

class _MockNotes extends Mock implements NotesService {}

class _MockSleep extends Mock implements SleepService {}

/// The server's handwritten line for each Day state that reads data. States
/// without a data note get none.
String? dayNoteFor(DayPageState state) => switch (state) {
  DayPageState.loaded => 'a steady push',
  DayPageState.pastDay => 'a hard saturday',
  _ => null,
};

/// Puts a [DayController] over mock services for one Day OpenPencil state.
class DayViewFixture {
  final _MockDailyMetrics _metrics = _MockDailyMetrics();
  final _MockActivities _activities = _MockActivities();
  final _MockSeries _series = _MockSeries();
  final _MockProfileService _profile = _MockProfileService();
  final _MockAuthStorage _auth = _MockAuthStorage();
  final _MockNotes _notes = _MockNotes();
  final _MockSleep _sleep = _MockSleep();

  String _dayKey = dayToday;
  bool _strainSheet = false;

  void loaded({bool strainSheet = false}) {
    _dayKey = dayToday;
    _strainSheet = strainSheet;
    _stub(
      days: _days(dayToday),
      heartRate: _zoneHeartRate(),
      activities: _todayActivities(),
      note: dayNoteFor(DayPageState.loaded),
    );
  }

  void bigDay() {
    _dayKey = dayToday;
    _stub(
      days: _days(dayToday, selectedLoad: 30, baseline: 10),
      heartRate: _zoneHeartRate(),
      activities: _todayActivities(),
      note: dayNoteFor(DayPageState.loaded),
    );
  }

  void pastDay() {
    _dayKey = dayPast;
    _stub(
      days: _days(
        dayPast,
        selectedLoad: 16.2,
        baseline: 11.4,
        steps: 9480,
        kcal: 2310,
      ),
      heartRate: _zoneHeartRate(moderate: 66, high: 32),
      activities: _pastActivities(),
      note: dayNoteFor(DayPageState.pastDay),
    );
  }

  /// Makes the M and 6M range reads fail after a loaded state.
  void failRange() {
    for (final back in [-29, -179]) {
      when(
        () =>
            _metrics.fetchRange(from: shiftDayKey(_dayKey, back), to: _dayKey),
      ).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/daily-metrics',
        ),
      );
    }
  }

  void noActivities() {
    _dayKey = dayToday;
    _stub(days: _days(dayToday), heartRate: _zoneHeartRate());
  }

  /// The auto walk of frame 09, with the served suggestion whose id is that
  /// row's id.
  void workoutSuggestion() {
    _dayKey = dayToday;
    _stub(
      days: _days(dayToday),
      heartRate: _zoneHeartRate(),
      activities: _todayActivities(),
      note: dayNoteFor(DayPageState.loaded),
      suggestions: [_walkSuggestion()],
    );
  }

  void hrMissing() {
    _dayKey = dayToday;
    _stub(days: _days(dayToday), activities: _todayActivities());
  }

  void noTrend() {
    _dayKey = dayToday;
    _stub(
      days: _days(dayToday, weeklyNull: true),
      heartRate: _zoneHeartRate(),
      activities: _todayActivities(),
    );
  }

  void needsProfile() {
    _dayKey = dayToday;
    _stub(
      days: _days(dayToday, selectedNull: true),
      heartRate: _zoneHeartRate(),
      activities: _todayActivities(),
      noProfile: true,
    );
  }

  void error() {
    _dayKey = dayToday;
    _stubNotes();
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
    _stubNotes();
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
    when(() => _profile.showingPhoneCopy).thenReturn(false.obs);
    when(
      () => _profile.fetchProfile(),
    ).thenAnswer((_) async => _profileDetails(dayCompleteProfile));
    when(() => _auth.readBattery()).thenAnswer((_) async => 84);
  }

  DayController put() {
    when(() => _sleep.changes).thenAnswer((_) => const Stream<String>.empty());
    final controller = DayController(
      dayKey: _dayKey,
      metrics: _metrics,
      activities: _activities,
      series: _series,
      profile: _profile,
      auth: _auth,
      notes: _notes,
      sleep: _sleep,
      sync: SyncRunsMock(),
      trends: TrendsService(
        dailyMetrics: _metrics,
        series: _series,
        sleep: _sleep,
        activities: _activities,
      ),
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
    List<WorkoutSuggestion> suggestions = const <WorkoutSuggestion>[],
    bool noProfile = false,
    String? note,
  }) {
    _stubNotes(note: note);
    when(
      () => _metrics.fetchRange(from: shiftDayKey(_dayKey, -30), to: _dayKey),
    ).thenAnswer((_) async => days);
    // The M and 6M ranges of the load card read the same served days.
    when(
      () => _metrics.fetchRange(from: shiftDayKey(_dayKey, -29), to: _dayKey),
    ).thenAnswer((_) async => days.sublist(1));
    when(
      () => _metrics.fetchRange(from: shiftDayKey(_dayKey, -179), to: _dayKey),
    ).thenAnswer((_) async => days);
    when(
      () => _series.fetchHeartRateForDay(_dayKey),
    ).thenAnswer((_) async => heartRate);
    when(
      () => _activities.fetchDay(_dayKey),
    ).thenAnswer((_) async => activities);
    when(
      () => _activities.fetchSuggestions(),
    ).thenAnswer((_) async => suggestions);
    when(() => _profile.showingPhoneCopy).thenReturn(false.obs);
    when(() => _profile.fetchProfile()).thenAnswer(
      (_) async => _profileDetails(noProfile ? null : dayCompleteProfile),
    );
    when(() => _auth.readBattery()).thenAnswer((_) async => 84);
  }

  /// The server's notes for the fixture's day: one line for this row's slot
  /// when the state has one.
  void _stubNotes({String? note}) {
    when(() => _notes.fetchDay(_dayKey)).thenAnswer(
      (_) async => DayNotes(
        dayKey: _dayKey,
        notes: {if (note != null) DayController.noteSlot: note},
      ),
    );
  }
}

/// The OpenPencil's 30-day chart heights, oldest first.
const List<int> _heroBarHeights = [
  16,
  26,
  12,
  34,
  22,
  38,
  18,
  30,
  14,
  36,
  20,
  28,
  10,
  32,
  24,
  40,
  18,
  34,
  14,
  26,
  22,
  38,
  16,
  30,
  12,
  36,
  20,
  28,
  34,
  40,
];

/// The OpenPencil's weekly chart heights, Monday to Sunday.
const List<int> _weeklyBarHeights = [26, 34, 20, 38, 30, 16, 40];

/// 31 days ending on [dayKey]. The comparison chart shows the last 30; the
/// oldest day is only in the 30-day average and is set to hit [baseline].
List<DayMetric> _days(
  String dayKey, {
  double selectedLoad = 12.4,
  double baseline = 8.9,
  int? steps = 11240,
  int? kcal = 2480,
  bool selectedNull = false,
  bool weeklyNull = false,
}) {
  final heroLoads = [
    for (final height in _heroBarHeights) selectedLoad * (height - 10) / 30,
  ];
  final weeklyLoads = [
    for (final height in _weeklyBarHeights) selectedLoad * (height - 16) / 24,
  ];
  final loads = <double?>[
    null,
    ...heroLoads.sublist(0, 23),
    ...weeklyLoads.sublist(0, 6),
    selectedNull ? null : selectedLoad,
  ];
  if (weeklyNull) {
    for (var i = 24; i <= 29; i++) {
      loads[i] = null;
    }
  }
  final historySum = loads
      .skip(1)
      .take(29)
      .fold<double>(0, (sum, load) => sum + (load ?? 0));
  final historyCount = loads
      .skip(1)
      .take(29)
      .where((load) => load != null)
      .length;
  loads[0] = baseline * (historyCount + 1) - historySum;
  return [
    for (var i = 0; i < 31; i++)
      DayMetric(
        dayKey: shiftDayKey(dayKey, i - 30),
        trainingLoad: loads[i],
        steps: i == 30 ? steps : null,
        dayCaloriesKcal: i == 30 ? kcal : null,
      ),
  ];
}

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

const String walkAutoId = 'u1733015100';

WorkoutSuggestion _walkSuggestion() => WorkoutSuggestion(
  id: walkAutoId,
  start: DateTime.utc(2026, 11, 30, 12, 35),
  end: DateTime.utc(2026, 11, 30, 13, 10),
  sportId: 'walk',
  sportName: 'Walking',
);

ActivityMetric _activity({
  String? id,
  required ActivityKind kind,
  required DateTime startedAt,
  required int durationSec,
  required String sportName,
  required int sportType,
}) => ActivityMetric(
  id: id ?? 'w${startedAt.millisecondsSinceEpoch ~/ 1000}',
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
    id: walkAutoId,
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

UserProfileDetails _profileDetails(UserProfile? profile) => UserProfileDetails(
  name: profile?.name,
  birthDate: profile?.birthDate,
  sex: profile?.sex,
  heightCm: profile?.heightCm,
  weightKg: profile?.weightKg,
);
