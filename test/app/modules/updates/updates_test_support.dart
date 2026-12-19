import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/app_release.dart';
import 'package:heliolytics/app/data/models/app_update_capability.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/app/app_update_capabilities_service.dart';
import 'package:heliolytics/app/data/services/app/app_version_service.dart';
import 'package:heliolytics/app/data/services/app/release_service.dart';
import 'package:heliolytics/app/data/services/storage/update_check_storage.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/modules/updates/controllers/updates_controller.dart';

import '../../../support/hr_zones_support.dart';
import '../../../support/memory_settings.dart';

class MockReleaseService extends Mock implements ReleaseService {}

class MockUpdateCapabilities extends Mock
    implements AppUpdateCapabilitiesService {}

class MockWorkoutRecorder extends Mock implements WorkoutRecorderService {}

/// The installed version the controller compares against, `1.0.2`.
AppVersionService installedVersion([String version = '1.0.2']) =>
    AppVersionService()..version.value = version;

/// A storage over the in-memory settings store.
UpdateCheckStorage updateStorage() => UpdateCheckStorage(testSettings);

AppRelease release({
  String version = '1.1.0',
  List<String> notes = const ['Sleep plan nudges'],
  int? sizeBytes = 18000000,
  String? pageUrl,
}) => AppRelease(
  version: version,
  notes: notes,
  apkUrl: 'https://example.invalid/app-$version.apk',
  sizeBytes: sizeBytes,
  sha256: 'aa',
  signingCert: 'sha256:11aa22bb33cc',
  pageUrl: pageUrl,
);

AppUpdateCapability capability({
  int downloadedBytes = 18000000,
  bool checksumMatches = true,
  bool signatureMatches = true,
  bool installAllowed = true,
  bool installed = false,
  String? error,
}) => AppUpdateCapability(
  downloadedBytes: downloadedBytes,
  checksumMatches: checksumMatches,
  signatureMatches: signatureMatches,
  installAllowed: installAllowed,
  installed: installed,
  error: error,
);

/// A live workout the recorder reports, so the install waits for it.
WorkoutRecording runningRecording() => _recording(
  WorkoutSession(
    sportId: 'run',
    state: WorkoutSessionState.recording,
    startedAt: DateTime.utc(2026, 12, 12, 6),
  ),
);

/// A workout that has ended: the recorder keeps it in memory, and an install
/// does not wait for it.
WorkoutRecording finishedRecording() => _recording(
  WorkoutSession(
    sportId: 'run',
    state: WorkoutSessionState.finished,
    startedAt: DateTime.utc(2026, 12, 12, 6),
    endedAt: DateTime.utc(2026, 12, 12, 7),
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

/// A controller over the mocks with a clock the test controls.
UpdatesController updatesController({
  required MockReleaseService releases,
  required MockUpdateCapabilities capabilities,
  required AppVersionService version,
  required UpdateCheckStorage storage,
  required MockWorkoutRecorder recorder,
  ConnectivityState? connectivity,
  DateTime Function()? now,
  Future<bool> Function(Uri uri)? launch,
}) => UpdatesController(
  releases: releases,
  capabilities: capabilities,
  version: version,
  storage: storage,
  connectivity: connectivity ?? ConnectivityState(),
  recorder: recorder,
  now: now ?? () => DateTime.utc(2026, 12, 12, 9),
  launch: launch,
);
