import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/app_release.dart';
import 'package:heliolytics/data/models/app_update_capability.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/api/fixture_store.dart';
import 'package:heliolytics/data/services/app/app_update_capabilities_service.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/data/services/storage/update_check_storage.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';

/// The Updates states OpenPencil draws, strongest first, in the order
/// [UpdatesController.pageState] checks them.
///
/// 1. [checking]: a release check runs.
/// 2. [installing]: the APK checks out and the phone installs it; it stays
///    here after a finished install because the app closes next.
/// 3. [downloading]: the APK is downloading.
/// 4. [failed]: a download or install failed, including a checksum or
///    signature mismatch. It outranks the rest because it is what the banner
///    explains.
/// 5. [installsNotAllowed]: Android does not let this app install packages.
/// 6. [waitsForWorkout]: a new version waits for the running workout to end.
/// 7. [offline]: the last check could not reach the server, or the phone is
///    offline with no release loaded.
/// 8. [available]: a release newer than the installed version.
/// 9. [notServed]: the server has no release route.
/// 10. [checkFailed]: the server answered the last check with an error.
/// 11. [upToDate]: nothing newer.
enum UpdatesState {
  checking,
  installing,
  downloading,
  failed,
  installsNotAllowed,
  waitsForWorkout,
  offline,
  available,
  notServed,
  checkFailed,
  upToDate,
}

/// Why a download or install stopped, for the banner's one-line reason.
enum UpdateFailure {
  /// The APK's sha256 does not match the release.
  checksum,

  /// The APK is not signed by the release's certificate.
  signature,

  /// The phone cannot download or install yet.
  unavailable,

  /// The download request itself failed.
  download,

  /// The install request itself failed, or reported no install.
  install,
}

/// You and settings: Updates.
///
/// The newest release comes from [ReleaseService]; the download, its checks
/// and the install come from [AppUpdateCapabilitiesService], which reports
/// [CapabilityUnavailable] outside demo. [UpdateCheckStorage] keeps the daily
/// switch and the last check, [ConnectivityState] says when the phone is
/// offline, and [WorkoutRecorderService] tells whether a workout is running.
class UpdatesController extends GetxController {
  UpdatesController({
    required ReleaseService releases,
    required AppUpdateCapabilitiesService capabilities,
    required AppVersionService version,
    required UpdateCheckStorage storage,
    required ConnectivityState connectivity,
    required WorkoutRecorderService recorder,
    DateTime Function()? now,
    Future<bool> Function(Uri uri)? launch,
  }) : _releases = releases,
       _capabilities = capabilities,
       _version = version,
       _storage = storage,
       _connectivity = connectivity,
       _recorder = recorder,
       _now = now ?? DateTime.now,
       _launch = launch ?? _launchExternal;

  final ReleaseService _releases;
  final AppUpdateCapabilitiesService _capabilities;
  final AppVersionService _version;
  final UpdateCheckStorage _storage;
  final ConnectivityState _connectivity;
  final WorkoutRecorderService _recorder;
  final DateTime Function() _now;
  final Future<bool> Function(Uri uri) _launch;

  static Future<bool> _launchExternal(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  final Rxn<AppRelease> _release = Rxn<AppRelease>();
  final RxInt _downloadedBytes = 0.obs;
  final Rx<UpdateFailure?> _failure = Rxn<UpdateFailure>();
  final RxBool _checking = false.obs;
  final RxBool _downloading = false.obs;
  final RxBool _installing = false.obs;
  final RxBool _installsBlocked = false.obs;
  final RxBool _waitingForWorkout = false.obs;

  Future<void>? _checkInFlight;
  bool _installInFlight = false;

  /// Bumped by each check, so only the newest check's reply is applied.
  int _checkToken = 0;

  /// Bumped by each install and by [cancel], so late progress and results of
  /// a cancelled or superseded install are dropped.
  int _installToken = 0;

  /// True once [AppUpdateCapabilitiesService.install] reported the install.
  bool _installed = false;

  bool _closed = false;

  /// True when the last failed check found no release route on the server.
  bool _unserved = false;
  StreamSubscription<WorkoutRecording?>? _recordingSub;

  @override
  void onInit() {
    super.onInit();
    _recordingSub = _recorder.recording.listen(_onRecordingChanged);
    unawaited(check());
  }

  @override
  void onClose() {
    _closed = true;
    _checkToken++;
    _installToken++;
    unawaited(_recordingSub?.cancel());
    super.onClose();
  }

  /// Asks the server for the newest release.
  ///
  /// Single-flight: a call while one runs returns that run. Only the newest
  /// run's reply is applied. A success records [UpdateCheckResult.available]
  /// or [UpdateCheckResult.upToDate]; a failure records
  /// [UpdateCheckResult.offline] when the phone is offline or no reply
  /// arrived, otherwise [UpdateCheckResult.failed]. The last good release
  /// stays on a failure.
  Future<void> check() async {
    final running = _checkInFlight;
    if (running != null) return running;
    final token = ++_checkToken;
    final future = _runCheck(token);
    _checkInFlight = future;
    try {
      await future;
    } finally {
      if (token == _checkToken) _checkInFlight = null;
    }
  }

  Future<void> _runCheck(int token) async {
    _checking.value = true;
    try {
      final latest = await _releases.latest();
      if (_staleCheck(token)) return;
      _applyRelease(latest);
      _unserved = false;
      await _storage.recordCheck(_resultFor(latest), at: _now());
    } catch (error) {
      if (_staleCheck(token)) return;
      AppLogger.instance.log(
        'Update check failed',
        tag: 'updates',
        error: error,
      );
      _unserved = error is ApiException && error.isUnservedRoute;
      final result = _couldNotReach(error)
          ? UpdateCheckResult.offline
          : UpdateCheckResult.failed;
      await _storage.recordCheck(result, at: _now());
    } finally {
      if (!_staleCheck(token)) _checking.value = false;
    }
  }

  UpdateCheckResult _resultFor(AppRelease latest) =>
      latest.isNewerThan(installedVersion)
      ? UpdateCheckResult.available
      : UpdateCheckResult.upToDate;

  void _applyRelease(AppRelease latest) => _release.value = latest;

  bool _staleCheck(int token) => _closed || token != _checkToken;

  /// True when the check could not reach the server: the phone knows it is
  /// offline, or no reply arrived (Dio throws then, and [ApiService] rethrows
  /// it unchanged).
  bool _couldNotReach(Object error) =>
      _connectivity.offline.value ||
      (error is DioException && error.response == null);

  /// Downloads and installs the newer release.
  ///
  /// Order: a running workout first (state [UpdatesState.waitsForWorkout],
  /// nothing downloads), then Android's install permission (state
  /// [UpdatesState.installsNotAllowed] when refused), then the download with
  /// its progress, then the checksum and signature checks, then the install.
  ///
  /// A [CapabilityUnavailable] at any step fails with
  /// [UpdateFailure.unavailable]; any other error fails with
  /// [UpdateFailure.download] up to the checks, [UpdateFailure.checksum] or
  /// [UpdateFailure.signature] when a check disagrees, and
  /// [UpdateFailure.install] for the install itself. The install only counts
  /// when the phone reports `installed`.
  Future<void> install() async {
    if (_installInFlight) return;
    final current = _release.value;
    if (current == null || !current.isNewerThan(installedVersion)) return;
    _installInFlight = true;
    final token = ++_installToken;
    _failure.value = null;
    _installsBlocked.value = false;
    _waitingForWorkout.value = false;
    _downloading.value = false;
    _installing.value = false;
    _downloadedBytes.value = 0;
    try {
      if (_workoutRunning(_recorder.recording.value)) {
        _waitingForWorkout.value = true;
        return;
      }
      if (!await _allowed(token)) return;
      final found = await _download(current, token);
      if (found == null || _staleInstall(token)) return;
      if (!found.checksumMatches) {
        _failure.value = UpdateFailure.checksum;
        return;
      }
      if (!found.signatureMatches) {
        _failure.value = UpdateFailure.signature;
        return;
      }
      await _install(current, token);
    } finally {
      _installInFlight = false;
    }
  }

  /// Reads Android's install permission; false ends the install when refused.
  Future<bool> _allowed(int token) async {
    final bool allowed;
    try {
      allowed = await _capabilities.installAllowed();
    } on CapabilityUnavailable {
      _failure.value = UpdateFailure.unavailable;
      return false;
    } catch (_) {
      _failure.value = UpdateFailure.download;
      return false;
    }
    if (_staleInstall(token)) return false;
    if (!allowed) _installsBlocked.value = true;
    return allowed;
  }

  /// Downloads the APK, keeping its progress; null when it failed or was
  /// cancelled.
  Future<AppUpdateCapability?> _download(AppRelease current, int token) async {
    _downloading.value = true;
    try {
      return await _capabilities.download(
        current,
        onProgress: (bytes) {
          if (_staleInstall(token)) return;
          _downloadedBytes.value = bytes;
        },
      );
    } on CapabilityUnavailable {
      _failure.value = UpdateFailure.unavailable;
      return null;
    } catch (_) {
      _failure.value = UpdateFailure.download;
      return null;
    } finally {
      _downloading.value = false;
    }
  }

  Future<void> _install(AppRelease current, int token) async {
    _installing.value = true;
    final AppUpdateCapability done;
    try {
      done = await _capabilities.install(current);
    } on CapabilityUnavailable {
      _installing.value = false;
      _failure.value = UpdateFailure.unavailable;
      return;
    } catch (_) {
      _installing.value = false;
      _failure.value = UpdateFailure.install;
      return;
    }
    if (_staleInstall(token)) return;
    if (!done.installed) {
      _installing.value = false;
      _failure.value = UpdateFailure.install;
      return;
    }
    _installed = true;
  }

  bool _staleInstall(int token) => _closed || token != _installToken;

  /// Stops a running download: late progress and results are dropped, the
  /// progress resets and the page goes back to [UpdatesState.available].
  void cancel() {
    if (!_downloading.value) return;
    _installToken++;
    _downloading.value = false;
    _downloadedBytes.value = 0;
  }

  /// Runs the failed action again: [install] after a download or install
  /// failure, [check] after a check that was offline or failed. A page with
  /// neither does nothing.
  Future<void> retry() async {
    if (_failure.value != null) {
      _failure.value = null;
      await install();
      return;
    }
    final result = _storage.lastResult.value;
    if (result == UpdateCheckResult.offline ||
        result == UpdateCheckResult.failed) {
      await check();
    }
  }

  /// The recorder keeps a finished workout in memory, so a recording that is
  /// not finished is the only one an install has to wait for.
  static bool _workoutRunning(WorkoutRecording? value) =>
      value != null && value.session.state != WorkoutSessionState.finished;

  void _onRecordingChanged(WorkoutRecording? value) {
    if (!_workoutRunning(value) && _waitingForWorkout.value) {
      _waitingForWorkout.value = false;
    }
  }

  /// The clock the view draws the checked-ago lines with.
  DateTime get now => _now();

  /// Opens the release page from [AppRelease.pageUrl] in the phone's browser.
  ///
  /// Nothing changes on screen: the browser opens, or the failure is logged.
  /// The address the server sent is left as it is for [Uri.tryParse]; a
  /// release without one opens nothing.
  Future<void> openReleasePage() async {
    final raw = pageUrl;
    if (raw == null) return;
    final uri = Uri.tryParse(raw);
    if (uri == null) {
      AppLogger.instance.log(
        'Update release page is not a URL',
        tag: 'updates',
        error: raw,
      );
      return;
    }
    try {
      final opened = await _launch(uri);
      if (!opened) {
        AppLogger.instance.log(
          'Update release page did not open',
          tag: 'updates',
          error: uri,
        );
      }
    } catch (error) {
      AppLogger.instance.log(
        'Update release page failed',
        tag: 'updates',
        error: error,
      );
    }
  }

  /// The installed version, such as `1.0.2`; empty before it is read.
  String get installedVersion => _version.version.value;

  /// The newest release read, or null before the first check.
  AppRelease? get release => _release.value;

  /// The APK's size from the release; null when the server sent none.
  int? get sizeBytes => _release.value?.sizeBytes;

  /// Bytes of the APK on the phone so far.
  int get downloadedBytes => _downloadedBytes.value;

  /// Download progress from 0 to 1; null without a known size. The view maps
  /// it to OpenPencil's 30 dots.
  double? get progress {
    final size = sizeBytes;
    if (size == null || size <= 0) return null;
    return (_downloadedBytes.value / size).clamp(0.0, 1.0);
  }

  /// When the last check ran; null before the first.
  DateTime? get lastCheckedAt => _storage.lastCheckedAt.value;

  /// Why the last download or install stopped; null when none did.
  UpdateFailure? get failure => _failure.value;

  /// The release page URL from the release; null when the server sent none.
  String? get pageUrl => _release.value?.pageUrl;

  /// True once the phone reported the install; the app closes next.
  bool get isInstalled => _installed;

  /// The state OpenPencil draws, strongest first (see [UpdatesState]).
  UpdatesState get pageState {
    if (_checking.value) return UpdatesState.checking;
    if (_installing.value) return UpdatesState.installing;
    if (_downloading.value) return UpdatesState.downloading;
    if (_failure.value != null) return UpdatesState.failed;
    if (_installsBlocked.value) return UpdatesState.installsNotAllowed;
    if (_waitingForWorkout.value) return UpdatesState.waitsForWorkout;
    if (_offline) return UpdatesState.offline;
    final current = _release.value;
    if (current != null && current.isNewerThan(installedVersion)) {
      return UpdatesState.available;
    }
    if (_storage.lastResult.value == UpdateCheckResult.failed) {
      return _unserved ? UpdatesState.notServed : UpdatesState.checkFailed;
    }
    return UpdatesState.upToDate;
  }

  /// True when the last check could not reach the server, or the phone is
  /// offline with no release loaded.
  bool get _offline =>
      _storage.lastResult.value == UpdateCheckResult.offline ||
      (_connectivity.offline.value && _release.value == null);
}
