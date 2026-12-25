import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/models/workout_setup.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/modules/workouts/controllers/ready_controller.dart';

import '../../../support/hr_zones_support.dart';
import '../live_distance_test_support.dart';

mixin ReadyServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockReadyActivities extends Mock
    with ReadyServiceLifecycle
    implements ActivitiesService {}

class MockReadySetupStorage extends Mock implements WorkoutSetupStorage {}

class MockReadyLiveHr extends Mock
    with ReadyServiceLifecycle
    implements LiveHrService {}

class MockReadyBand extends Mock
    with ReadyServiceLifecycle
    implements BandSessionService {}

/// 11 December 2026, 06:00 UTC, which is 11:30 IST.
DateTime readyNow() => DateTime.utc(2026, 12, 11, 6);

void registerReadyFallbacks() {
  registerFallbackValue(const WorkoutSetup());
  registerFallbackValue(liveFallbackSession());
}

ActivityMetric readyWorkout({
  required String sportId,
  required DateTime startedAt,
  int durationSec = 2700,
  double? distanceM,
  int? calories,
  int? avgHr,
  int? maxHr,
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
    distanceM: distanceM,
    calories: calories,
    avgHr: avgHr,
    maxHr: maxHr,
    sportId: sportId,
  );
}

StrapBatteryStatus readyBatteryStatus({
  int level = 84,
  StrapChargeState chargeState = StrapChargeState.notCharging,
}) => StrapBatteryStatus(flags: 0, level: level, chargeState: chargeState);

/// The services behind one Ready controller, with a real recorder.
class ReadyHarness {
  ReadyHarness({
    this.storedSetup,
    this.activities = const [],
    LiveHrState live = const LiveHrState(phase: LiveHrPhase.fresh, bpm: 64),
    int? battery = 84,
    StrapBatteryStatus? batteryStatus,
    this.activitiesFail = false,
    this.locationAllowed = true,
    this.locationAfterRequest = true,
    this.activitiesGate,
    ConnectivityState? connectivity,
  }) : connectivity = connectivity ?? ConnectivityState() {
    when(() => readActivities.fetchRange(any(), any())).thenAnswer((_) async {
      final gate = activitiesGate;
      if (gate != null) return gate.future;
      if (activitiesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/activities',
        );
      }
      return activities;
    });
    when(() => storage.read(any())).thenAnswer((_) async => storedSetup);
    when(() => storage.save(any(), any())).thenAnswer((invocation) async {
      savedSetup = invocation.positionalArguments[1] as WorkoutSetup;
    });
    when(() => band.snapshot).thenReturn(snapshot);
    when(() => band.savedBattery()).thenAnswer((_) async => battery);
    when(
      () => band.batteryStatus,
    ).thenReturn(Rxn<StrapBatteryStatus>(batteryStatus));
    when(() => liveHr.state).thenReturn(live.obs);
    when(() => liveHr.startMonitoring()).thenAnswer((_) async {});
    when(() => liveHr.stopMonitoring()).thenAnswer((_) async {});
  }

  final WorkoutSetup? storedSetup;
  final List<ActivityMetric> activities;
  bool activitiesFail;
  bool locationAllowed;
  final bool locationAfterRequest;
  final Completer<List<ActivityMetric>>? activitiesGate;
  final ConnectivityState connectivity;

  final readActivities = MockReadyActivities();
  final storage = MockReadySetupStorage();
  final liveHr = MockReadyLiveHr();
  final band = MockReadyBand();
  final snapshot = const BandSessionSnapshot().obs;
  final hrZones = resolvedHrZones();
  final positions = FakeWorkoutPositionSource();
  late final uploader = acceptingUploader();
  late final recorder = WorkoutRecorderService(
    uploader: uploader,
    hrZones: hrZones,
    positionSource: positions,
    stepSource: FakeWorkoutStepSource(),
    now: readyNow,
  );

  WorkoutSetup? savedSetup;
  int routeAsks = 0;

  ReadyController controller({Sport? sport, DateTime? now}) => ReadyController(
    sport: sport ?? sportById('run')!,
    activities: readActivities,
    recorder: recorder,
    setupStorage: storage,
    liveHr: liveHr,
    band: band,
    connectivity: connectivity,
    hrZones: hrZones,
    now: () => now ?? readyNow(),
    locationAllowed: () async => locationAllowed,
    requestLocationPermission: () async => locationAfterRequest,
    askForRoute: () async => routeAsks++,
  );
}
