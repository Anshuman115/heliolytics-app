import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/activity_detail.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/interval_plan.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/strap_battery_status.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_plans_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';

import '../../../../support/hr_zones_support.dart';
import '../../../../support/memory_settings.dart';

mixin ReadyServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockReadyActivities extends Mock
    with ReadyServiceLifecycle
    implements ActivitiesService {}

class MockReadyPlans extends Mock
    with ReadyServiceLifecycle
    implements WorkoutPlansService {}

class MockReadySetupStorage extends Mock implements WorkoutSetupStorage {}

class MockReadyNotes extends Mock
    with ReadyServiceLifecycle
    implements NotesService {}

class MockReadyLiveHr extends Mock
    with ReadyServiceLifecycle
    implements LiveHrService {}

class MockReadyBand extends Mock
    with ReadyServiceLifecycle
    implements BandSessionService {}

class MockReadyProfile extends Mock
    with ReadyServiceLifecycle
    implements ProfileService {}

/// 11 December 2026, 06:00 UTC, which is 11:30 IST.
DateTime readyNow() => DateTime.utc(2026, 12, 11, 6);

const String readyDayKey = '2026-12-11';

void registerReadyFallbacks() {
  registerFallbackValue(const WorkoutSetup());
  registerFallbackValue(
    const IntervalPlan(id: '', name: '', reps: 1, restSec: 0, sportId: 'run'),
  );
}

ActivityMetric readyWorkout({
  required String sportId,
  required DateTime startedAt,
  int durationSec = 2700,
  double? distanceM,
  int? sets,
  int? calories,
  int? avgHr,
  int? maxHr,
  int? minHr,
  String? id,
  String dayKey = '',
}) {
  final sport = sportById(sportId)!;
  return ActivityMetric(
    kind: ActivityKind.workout,
    dayKey: dayKey.isEmpty
        ? startedAt.toIso8601String().substring(0, 10)
        : dayKey,
    startedAt: startedAt,
    endedAt: startedAt.add(Duration(seconds: durationSec)),
    durationSec: durationSec,
    sportType: sport.strapType ?? 0,
    sportName: '',
    hasDetail: true,
    id: id,
    distanceM: distanceM,
    sets: sets,
    calories: calories,
    avgHr: avgHr,
    maxHr: maxHr,
    minHr: minHr,
    sportId: sportId,
  );
}

ActivityDetail readyDetail({
  String id = 'act_hiit',
  int sportType = 49,
  int rounds = 8,
  String dayKey = '2026-12-01',
}) => ActivityDetail(
  id: id,
  kind: ActivityKind.workout,
  dayKey: dayKey,
  startedAt: DateTime.utc(2026, 12, 1, 5),
  endedAt: DateTime.utc(2026, 12, 1, 5, 40),
  durationSec: 2400,
  sportType: sportType,
  sportName: '',
  hasDetail: true,
  rounds: [
    for (var index = 0; index < rounds; index++)
      ActivityRound(round: index + 1, bpm: 160 + index),
  ],
);

StrapBatteryStatus readyBatteryStatus({
  int level = 84,
  StrapChargeState chargeState = StrapChargeState.notCharging,
}) => StrapBatteryStatus(
  flags: 0,
  level: level,
  chargeState: chargeState,
);

IntervalPlan readyPlan({
  String id = 'pln_tue',
  String name = 'Tue intervals',
  int reps = 6,
  int? repDistanceM = 400,
  int? repSec,
  int restSec = 90,
  String sportId = 'run',
}) => IntervalPlan(
  id: id,
  name: name,
  reps: reps,
  repDistanceM: repDistanceM,
  repSec: repSec,
  restSec: restSec,
  sportId: sportId,
);

/// A 24-year-old on 11 December 2026, so the OpenPencil zone edges hold.
UserProfileDetails readyProfile() =>
    UserProfileDetails(birthDate: DateTime.utc(2002, 05, 20));

WorkoutSetup readySetup(Sport sport, {WorkoutSetup? withValues}) =>
    withValues ?? WorkoutSetup.defaultsFor(sport);

/// The services behind one Ready controller, with a stub per card.
class ReadyHarness {
  ReadyHarness({
    this.storedSetup,
    List<ActivityMetric>? activities,
    List<IntervalPlan>? plans,
    Map<String, String>? notes,
    LiveHrState? live,
    this.battery = 84,
    this.batteryStatus,
    this.activitiesFail = false,
    this.plansFail = false,
    this.notesFail = false,
    this.detailRounds = 0,
    this.detailFail = false,
    this.locationAllowed = true,
    this.locationAfterRequest = true,
    this.activitiesGate,
    this.plansGate,
    this.saveGate,
    this.saveFail = false,
    UserProfileDetails? profile,
    this.profileFail = false,
    ConnectivityState? connectivity,
    HrZonesService? hrZones,
  }) : connectivity = connectivity ?? ConnectivityState(),
       profile = profile ?? readyProfile(),
       activities = activities ?? const [],
       plans = plans ?? const [],
       notes = notes ?? const {},
       _providedHrZones = hrZones {
    when(() => readActivities.fetchRange(any(), any())).thenAnswer((_) async {
      final gate = activitiesGate;
      if (gate != null) return gate.future;
      if (activitiesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/activities',
        );
      }
      return this.activities;
    });
    when(() => readPlans.fetch()).thenAnswer((_) async {
      final gate = plansGate;
      if (gate != null) return gate.future;
      if (plansFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/workout-plans',
        );
      }
      return this.plans;
    });
    when(() => readPlans.save(any())).thenAnswer((invocation) async {
      final gate = saveGate;
      final plan = invocation.positionalArguments.first as IntervalPlan;
      sentPlan = plan;
      if (gate != null) return gate.future;
      if (saveFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/workout-plans',
        );
      }
      return IntervalPlan(
        id: 'pln_saved',
        name: plan.name,
        reps: plan.reps,
        repDistanceM: plan.repDistanceM,
        repSec: plan.repSec,
        restSec: plan.restSec,
        sportId: plan.sportId,
      );
    });
    when(() => storage.read(any())).thenAnswer((_) async => storedSetup);
    when(() => storage.save(any(), any())).thenAnswer((invocation) async {
      savedSetup = invocation.positionalArguments[1] as WorkoutSetup;
    });
    when(() => readActivities.fetchDetail(any())).thenAnswer((
      invocation,
    ) async {
      if (detailFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/activities/act_hiit',
        );
      }
      return readyDetail(
        id: invocation.positionalArguments.first as String,
        rounds: detailRounds,
      );
    });
    when(() => readNotes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/day-notes',
        );
      }
      return DayNotes(dayKey: readyDayKey, notes: this.notes);
    });
    when(() => band.savedBattery()).thenAnswer((_) async => battery);
    when(
      () => band.batteryStatus,
    ).thenReturn(Rxn<StrapBatteryStatus>(batteryStatus));
    when(() => readProfile.fetchProfile()).thenAnswer((_) async {
      if (profileFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: ProfileService.profilePath,
        );
      }
      return this.profile;
    });
    when(() => liveHr.state).thenReturn(
      (live ?? const LiveHrState(phase: LiveHrPhase.fresh, bpm: 64)).obs,
    );
    when(() => liveHr.startMonitoring()).thenAnswer((_) async {});
    when(() => liveHr.stopMonitoring()).thenAnswer((_) async {});
  }

  final WorkoutSetup? storedSetup;
  final List<ActivityMetric> activities;
  final List<IntervalPlan> plans;
  final Map<String, String> notes;
  final int? battery;
  final StrapBatteryStatus? batteryStatus;
  final bool activitiesFail;
  final bool plansFail;
  final bool notesFail;
  final int detailRounds;
  final bool detailFail;
  final bool saveFail;
  final UserProfileDetails profile;
  final bool profileFail;
  final bool locationAllowed;
  final bool locationAfterRequest;
  final Completer<List<ActivityMetric>>? activitiesGate;
  final Completer<List<IntervalPlan>>? plansGate;
  final Completer<IntervalPlan>? saveGate;
  final ConnectivityState connectivity;

  final readActivities = MockReadyActivities();
  final readPlans = MockReadyPlans();
  final storage = MockReadySetupStorage();
  final readNotes = MockReadyNotes();
  final liveHr = MockReadyLiveHr();
  final band = MockReadyBand();
  final readProfile = MockReadyProfile();
  final HrZonesService? _providedHrZones;
  late final hrZones =
      _providedHrZones ??
      offlineHrZones(profile: readProfile, settings: testSettings, now: readyNow);

  WorkoutSetup? savedSetup;
  IntervalPlan? sentPlan;

  ReadyController controller({Sport? sport, DateTime? now}) {
    return ReadyController(
      sport: sport ?? sportById('run')!,
      activities: readActivities,
      plans: readPlans,
      setupStorage: storage,
      notes: readNotes,
      liveHr: liveHr,
      band: band,
      connectivity: connectivity,
      hrZones: hrZones,
      now: () => now ?? readyNow(),
      locationAllowed: () async => locationAllowed,
      requestLocationPermission: () async => locationAfterRequest,
    );
  }
}
