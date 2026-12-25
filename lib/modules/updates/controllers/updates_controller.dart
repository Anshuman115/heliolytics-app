import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/app_release.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/app/app_update_service.dart';
import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';

/// The page's states, strongest first, in the order
/// [UpdatesController.pageState] checks them.
enum UpdatesState {
  checking,
  installing,
  downloading,
  failed,
  installsNotAllowed,
  waitsForWorkout,

  /// Check now got no reply.
  offline,

  /// Check now got a reply it could not use.
  checkFailed,
  available,

  /// No check has answered yet.
  unchecked,
  upToDate,
}

/// You and settings: Updates.
class UpdatesController extends GetxController {
  UpdatesController({
    required ReleaseService releases,
    required AppUpdateService updates,
    required WorkoutRecorderService recorder,
    DateTime Function()? now,
    Future<bool> Function(Uri uri)? launch,
    Future<List<ConnectivityResult>> Function()? connection,
  }) : _releases = releases,
       _updates = updates,
       _recorder = recorder,
       _now = now ?? DateTime.now,
       _launch = launch ?? _launchExternal,
       _connection = connection ?? Connectivity().checkConnectivity;

  final ReleaseService _releases;
  final AppUpdateService _updates;
  final WorkoutRecorderService _recorder;
  final DateTime Function() _now;
  final Future<bool> Function(Uri uri) _launch;
  final Future<List<ConnectivityResult>> Function() _connection;

  static Future<bool> _launchExternal(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  final RxBool _checking = false.obs;
  final Rxn<ReleaseCheckFailure> _checkFailure = Rxn<ReleaseCheckFailure>();
  final Rxn<UpdateStep> _step = Rxn<UpdateStep>();
  final RxDouble _progress = 0.0.obs;
  final Rxn<UpdateFailure> _failure = Rxn<UpdateFailure>();
  final RxBool _installsBlocked = false.obs;
  final RxBool _waitingForWorkout = false.obs;
  final RxBool _mobileData = false.obs;

  bool _starting = false;
  bool _closed = false;
  StreamSubscription<UpdateEvent>? _installSub;
  StreamSubscription<WorkoutRecording?>? _recordingSub;

  @override
  void onInit() {
    super.onInit();
    _recordingSub = _recorder.recording.listen(_onRecordingChanged);
    unawaited(_readConnection());
  }

  @override
  void onClose() {
    _closed = true;
    cancel();
    unawaited(_installSub?.cancel());
    unawaited(_recordingSub?.cancel());
    super.onClose();
  }

  Future<void> _readConnection() async {
    try {
      final results = await _connection();
      if (_closed) return;
      _mobileData.value =
          results.contains(ConnectivityResult.mobile) &&
          !results.contains(ConnectivityResult.wifi);
    } catch (error) {
      AppLogger.instance.log(
        'Update connection read failed',
        tag: 'updates',
        error: error,
      );
    }
  }

  Future<void> check() async {
    if (_checking.value) return;
    _checking.value = true;
    _checkFailure.value = null;
    _failure.value = null;
    _installsBlocked.value = false;
    final failure = await _releases.check();
    if (_closed) return;
    _checkFailure.value = failure;
    _checking.value = false;
  }

  /// A running workout and a missing install permission stop it before
  /// anything downloads.
  Future<void> install() async {
    final latest = release;
    if (_starting || _step.value == UpdateStep.downloading) return;
    if (latest == null || !latest.canInstall || !_isNewer(latest)) return;
    _starting = true;
    try {
      await _installSub?.cancel();
      _step.value = null;
      _progress.value = 0;
      _failure.value = null;
      _checkFailure.value = null;
      _installsBlocked.value = false;
      _waitingForWorkout.value = false;
      if (_workoutRunning(_recorder.recording.value)) {
        _waitingForWorkout.value = true;
        return;
      }
      final allowed = await _updates.installAllowed();
      if (_closed) return;
      if (!allowed) {
        _installsBlocked.value = true;
        return;
      }
      _step.value = UpdateStep.downloading;
      _installSub = _updates
          .install(latest)
          .listen(_onUpdate, onError: _onUpdateError);
    } catch (error) {
      _onUpdateError(error);
    } finally {
      _starting = false;
    }
  }

  void _onUpdate(UpdateEvent event) {
    switch (event.step) {
      case UpdateStep.downloading:
        _progress.value = event.progress ?? _progress.value;
        _step.value = UpdateStep.downloading;
      case UpdateStep.installing || UpdateStep.installed:
        _progress.value = 1;
        _step.value = event.step;
      case UpdateStep.cancelled:
        _step.value = null;
      case UpdateStep.failed:
        _step.value = null;
        _failure.value = event.failure ?? UpdateFailure.install;
    }
  }

  void _onUpdateError(Object error) {
    AppLogger.instance.log('Update failed', tag: 'updates', error: error);
    if (_closed) return;
    _step.value = null;
    _failure.value = UpdateFailure.install;
  }

  Future<void> allowInstalls() async {
    final allowed = await _updates.askToAllowInstalls();
    if (_closed || !allowed) return;
    await install();
  }

  /// Stops a running download.
  void cancel() {
    if (_step.value != UpdateStep.downloading) return;
    unawaited(_installSub?.cancel());
    _step.value = null;
    _progress.value = 0;
    unawaited(_updates.cancel());
  }

  Future<void> retry() => _failure.value != null ? install() : check();

  static bool _workoutRunning(WorkoutRecording? value) =>
      value != null && value.session.state != WorkoutSessionState.finished;

  void _onRecordingChanged(WorkoutRecording? value) {
    if (!_workoutRunning(value)) _waitingForWorkout.value = false;
  }

  Future<void> openReleasePage() async {
    final uri = Uri.tryParse(release?.pageUrl ?? ReleaseService.releasesPage);
    if (uri == null) return;
    try {
      if (await _launch(uri)) return;
      AppLogger.instance.log(
        'Update release page did not open',
        tag: 'updates',
        error: uri,
      );
    } catch (error) {
      AppLogger.instance.log(
        'Update release page failed',
        tag: 'updates',
        error: error,
      );
    }
  }

  bool _isNewer(AppRelease latest) => latest.isNewerThan(installedVersion);

  DateTime get now => _now();

  String get installedVersion => _releases.installedVersion;

  AppRelease? get release => _releases.release;

  int? get sizeBytes => release?.sizeBytes;

  double get progress => _progress.value;

  int get downloadedBytes => ((sizeBytes ?? 0) * _progress.value).round();

  DateTime? get lastCheckedAt => _releases.lastCheckedAt;

  UpdateFailure? get failure => _failure.value;

  ReleaseCheckFailure? get checkFailure => _checkFailure.value;

  bool get onMobileData => _mobileData.value;

  UpdatesState get pageState {
    if (_checking.value) return UpdatesState.checking;
    switch (_step.value) {
      case UpdateStep.installing || UpdateStep.installed:
        return UpdatesState.installing;
      case UpdateStep.downloading:
        return UpdatesState.downloading;
      case UpdateStep.cancelled || UpdateStep.failed || null:
        break;
    }
    if (_failure.value != null) return UpdatesState.failed;
    if (_installsBlocked.value) return UpdatesState.installsNotAllowed;
    if (_waitingForWorkout.value) return UpdatesState.waitsForWorkout;
    switch (_checkFailure.value) {
      case ReleaseCheckFailure.offline:
        return UpdatesState.offline;
      case ReleaseCheckFailure.rateLimited || ReleaseCheckFailure.unreadable:
        return UpdatesState.checkFailed;
      case null:
        break;
    }
    final latest = release;
    if (latest != null && _isNewer(latest)) return UpdatesState.available;
    return lastCheckedAt == null
        ? UpdatesState.unchecked
        : UpdatesState.upToDate;
  }
}
