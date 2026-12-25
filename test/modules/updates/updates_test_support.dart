import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/app_release.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/app/app_update_service.dart';
import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';

import '../../support/hr_zones_support.dart';

/// A release service whose answers the test sets.
class FakeReleases extends GetxService implements ReleaseService {
  FakeReleases({
    AppRelease? release,
    DateTime? checkedAt,
    this.installedVersion = '1.0.2',
  }) : latest = Rxn<AppRelease>(release),
       checkedAt = Rxn<DateTime>(checkedAt);

  final Rxn<AppRelease> latest;
  final Rxn<DateTime> checkedAt;
  int checks = 0;

  /// What the next [check] returns.
  Future<ReleaseCheckFailure?> Function() answer = () async => null;

  @override
  final String installedVersion;

  @override
  AppRelease? get release => latest.value;

  @override
  DateTime? get lastCheckedAt => checkedAt.value;

  @override
  String? get availableVersion =>
      release?.isNewerThan(installedVersion) ?? false ? release!.version : null;

  @override
  Future<ReleaseCheckFailure?> check() {
    checks++;
    return answer();
  }

  @override
  Future<void> checkIfDue() async {}
}

/// An installer whose download events the test sends.
class FakeUpdates extends GetxService implements AppUpdateService {
  bool allowed = true;
  bool allowsWhenAsked = true;
  int installs = 0;
  int cancels = 0;

  /// Events sent as soon as a download starts.
  List<UpdateEvent> events = const [];
  StreamController<UpdateEvent>? stream;

  @override
  Future<bool> installAllowed() async => allowed;

  @override
  Future<bool> askToAllowInstalls() async => allowed = allowsWhenAsked;

  @override
  Stream<UpdateEvent> install(AppRelease release) {
    installs++;
    final controller = stream = StreamController<UpdateEvent>();
    events.forEach(controller.add);
    return controller.stream;
  }

  @override
  Future<void> cancel() async => cancels++;

  @override
  Future<void> clear() async {}
}

class MockWorkoutRecorder extends Mock implements WorkoutRecorderService {}

AppRelease release({
  String version = '1.1.0',
  List<String> notes = const ['Sleep plan nudges'],
  bool apk = true,
}) => AppRelease(
  version: version,
  notes: notes,
  publishedAt: DateTime.utc(2026, 12, 10, 12),
  pageUrl: 'https://example.invalid/releases',
  apkUrl: apk ? 'https://example.invalid/app.apk' : null,
  sizeBytes: apk ? 18000000 : null,
  sha256: apk ? 'aa' : null,
);

/// A live workout the recorder reports, so the install waits for it.
WorkoutRecording runningRecording() => _recording(
  WorkoutSession(
    sportId: 'run',
    state: WorkoutSessionState.recording,
    startedAt: DateTime.utc(2026, 12, 12, 6),
  ),
);

WorkoutRecording _recording(WorkoutSession session) => WorkoutRecording(
  session: session,
  zones: testHrZoneProfile,
  gpsAccuracyM: 4,
  findingGps: false,
  autoPauseAfter: const Duration(minutes: 8),
  stillSince: null,
  estimateDistanceM: 0,
  estimatePaceSecPerKm: 0,
  avgPaceSecPerKm: null,
  avgBpm: null,
  kcal: null,
);

/// A recorder stub whose [WorkoutRecorderService.recording] is [live], so a
/// test can start and end a workout by changing that value.
MockWorkoutRecorder recorderStub({WorkoutRecording? live}) {
  final mock = MockWorkoutRecorder();
  final recording = Rx<WorkoutRecording?>(live);
  when(() => mock.recording).thenReturn(recording);
  return mock;
}
