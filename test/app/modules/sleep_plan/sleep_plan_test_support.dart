import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/morning_summary.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/goals_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/app/data/services/notifications/wind_down_delivery_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import '../../../support/memory_settings.dart';

/// The day both controllers run on: a Saturday, so today's night has no
/// result yet and the weekday and weekend wakes differ.
const String sleepToday = '2026-12-05';

/// The Friday before [sleepToday].
const String sleepFriday = '2026-12-04';

class MockSleepService extends Mock implements SleepService {}

class MockGoalsService extends Mock implements GoalsService {}

class MockProfileService extends Mock implements ProfileService {}

class MockDailyMetricsService extends Mock implements DailyMetricsService {}

class MockNotesService extends Mock implements NotesService {}

class MockNotificationPermission extends Mock
    implements NotificationPermission {}

class MockBandSessionService extends Mock implements BandSessionService {}

class MockVibrationPatternService extends Mock
    implements VibrationPatternService {}

class MockBandLink extends Mock implements BandLink {}

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockWindDownDeliveryService extends Mock
    with _ServiceLifecycle
    implements WindDownDeliveryService {}

/// A delivery service whose sync answers at once and is counted.
MockWindDownDeliveryService windDownDeliveryMock() {
  final delivery = MockWindDownDeliveryService();
  when(delivery.sync).thenAnswer((_) async {});
  return delivery;
}

/// A plan as the server serves it; [set] false leaves the lights out time
/// empty, the not set state.
SleepPlan planFixture({
  bool set = true,
  int? sleepNeedMin = 480,
  int? targetMin,
  SleepTargetSource? targetSource,
  String? wakeWeekday = '06:30',
  String? wakeWeekend = '08:00',
  String? daysMask = '1111100',
  int? windDownLeadMin = 45,
  SleepPlanNights? nightsWorn,
  List<SleepPlanNight>? nights,
  String? bedtime = '22:45',
}) => SleepPlan(
  sleepNeedMin: sleepNeedMin,
  targetMin: targetMin,
  targetSource: targetSource,
  wakeWeekday: wakeWeekday,
  wakeWeekend: wakeWeekend,
  daysMask: daysMask,
  windDownLeadMin: windDownLeadMin,
  bedtime: set ? bedtime : null,
  nightsWorn: nightsWorn,
  nights: nights,
);

/// The six finished nights OpenPencil's set frame draws, ending on 2026-12-04.
List<SleepPlanNight> planNights() => const [
  SleepPlanNight(dayKey: '2026-11-29', result: 'hit'),
  SleepPlanNight(dayKey: '2026-11-30', result: 'hit'),
  SleepPlanNight(dayKey: '2026-12-01', result: 'near'),
  SleepPlanNight(dayKey: '2026-12-02', result: 'hit'),
  SleepPlanNight(dayKey: '2026-12-03', result: 'miss'),
  SleepPlanNight(dayKey: '2026-12-04', result: 'hit'),
];

UserProfileDetails profileFixture({
  DateTime? birthDate,
  int? sleepNeedMin = 480,
  String? sleepNeedSource = 'age',
  int? sleepNeedAgeRangeMin,
  int? sleepNeedAgeRangeMax,
}) => UserProfileDetails(
  birthDate: birthDate ?? DateTime.utc(1990, 4, 12),
  sleepNeedMin: sleepNeedMin,
  sleepNeedSource: sleepNeedSource,
  sleepNeedAgeRangeMin: sleepNeedAgeRangeMin,
  sleepNeedAgeRangeMax: sleepNeedAgeRangeMax,
);

DayNotes notesFixture([String? line]) => DayNotes(
  dayKey: sleepToday,
  notes: line == null
      ? const {}
      : {
          'sleep.sleep-plan': line,
          'sleep.wind-down-reminder': line,
          'sleep.wake-buzz': line,
          'sleep.morning-summary': line,
        },
);

/// A night as the morning summary route serves it; OpenPencil's hit the plan frame
/// by default.
MorningSummary morningSummaryFixture({
  String dayKey = sleepToday,
  String? bedPlan = '22:45',
  String? wakePlan = '06:30',
  int? needMin = 450,
  String? bedActual = '22:52',
  String? wakeActual = '06:44',
  int? asleepMin = 466,
  int? bedDeltaMin = 7,
  int? wakeDeltaMin = 14,
  MorningSummaryAlarm? alarm,
  int? streak = 3,
}) => MorningSummary(
  dayKey: dayKey,
  plan: MorningSummaryPlan(bed: bedPlan, wake: wakePlan, sleepNeedMin: needMin),
  actual: MorningSummaryActual(
    bed: bedActual,
    wake: wakeActual,
    asleepMin: asleepMin,
  ),
  deltas: MorningSummaryDeltas(bedMin: bedDeltaMin, wakeMin: wakeDeltaMin),
  alarm:
      alarm ??
      MorningSummaryAlarm(
        firedAt: DateTime.utc(2026, 12, 5, 1, 0),
        skipped: false,
        stoppedAt: DateTime.utc(2026, 12, 5, 1, 1),
        stopTaps: 1,
      ),
  streak: streak,
);

/// A wake buzz storage over the in-memory settings store.
WakeBuzzStorage wakeBuzzStorage() => WakeBuzzStorage(testSettings);

DayMetric dayMetricFixture(
  String dayKey, {
  int? sleepScore,
  ReadinessBand? band,
}) => DayMetric(dayKey: dayKey, sleepScore: sleepScore, readinessBand: band);

/// A reminder storage over the in-memory settings store.
WindDownReminderStorage reminderStorage() =>
    WindDownReminderStorage(testSettings);

/// The band session state a mock reports; tests set its value.
Rx<BandSessionSnapshot> bandSnapshot({
  BandLinkState link = BandLinkState.connected,
}) => Rx(BandSessionSnapshot(linkState: link));
