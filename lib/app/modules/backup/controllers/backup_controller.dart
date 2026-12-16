import 'dart:async';
import 'dart:typed_data';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/backup_schedule.dart';
import 'package:heliolytics/app/data/models/backup_zip.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/models/import_result.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/backup/backup_capabilities_service.dart';
import 'package:heliolytics/app/data/services/backup/backup_settings_storage.dart';
import 'package:heliolytics/app/data/services/backup/export_service.dart';
import 'package:heliolytics/app/data/services/backup/import_service.dart';

/// The Backup states OpenPencil draws, in the order [BackupController.pageState]
/// checks them.
enum BackupPageState {
  restored,
  restoreConfirm,
  restoreList,
  running,
  ready,
  done,
  chooseFolder,
  failed,
  offline,
  firstUse,
  on,
}

/// Why a copy or a request failed, from the server's error code or the failed
/// request. The view turns this into OpenPencil's one-line reason.
enum BackupFailure { folderMissing, noSpace, writeFailed, network, server, unavailable }

/// The failed action the page's banner offers to retry.
enum BackupFailedAction { folder, daily, saveCopy }

/// What the confirm sheet will restore: a copy from the job's history or a zip
/// the owner picked from the phone.
class RestoreTarget {
  RestoreTarget.copy(ExportRun this.run) : file = null;
  RestoreTarget.file(BackupZip this.file) : run = null;

  /// A copy from the job's 30-day history; null for a picked file.
  final ExportRun? run;

  /// A zip picked from the phone; null for a listed copy.
  final BackupZip? file;

  /// The Asia/Kolkata day, for the confirm title; null when unknown.
  String? get dayKey => run?.dayKey ?? file?.dayKey;

  /// The file name the sheet shows; null when unknown.
  String? get fileName => run?.fileName ?? file?.fileName;

  /// The zip's size; null when the server or phone did not report one.
  int? get sizeBytes => run?.sizeBytes ?? file?.sizeBytes;

  /// The zip's table count; null for a picked file.
  int? get tableCount => run?.tableCount;
}

/// You and settings, Backup: the daily copy, its folder, the 30-day history,
/// the restore sheet and the folder picker.
///
/// The state OpenPencil draws, strongest first:
/// 1. [BackupPageState.restored]: a restore just finished, until dismissed.
/// 2. [BackupPageState.restoreConfirm]: a copy is picked and waits for its
///    confirm.
/// 3. [BackupPageState.restoreList]: the restore list is open.
/// 4. [BackupPageState.failed]: a start or status request failed. It outranks
///    a running job because the screen no longer knows the job's progress.
/// 5. [BackupPageState.offline]: a job runs but the link is down, so its
///    progress is paused; the offline banner's Retry reads it again.
/// 6. [BackupPageState.running]: a start request is in flight or the job runs.
/// 7. [BackupPageState.ready]: the server packed the zip and this phone has
///    not written it yet. It is not "Backed up".
/// 8. [BackupPageState.done]: a copy this session wrote to the phone, until
///    dismissed.
/// 9. [BackupPageState.chooseFolder]: the folder sheet is open.
/// 10. [BackupPageState.failed]: the last run failed. A new run outranks it,
///    so its response clears the old failure.
/// 11. [BackupPageState.offline]: saved labels are showing offline.
/// 12. [BackupPageState.firstUse]: the daily copy is off and no copy exists.
/// 13. [BackupPageState.on]: the usual screen.
class BackupController extends GetxController {
  BackupController({
    required ExportService exports,
    required ImportService imports,
    required BackupSettingsStorage settings,
    required BackupCapabilitiesService capabilities,
    required ConnectivityState connectivity,
    DateTime Function()? now,
  }) : _exports = exports,
       _imports = imports,
       _settings = settings,
       _capabilities = capabilities,
       _connectivity = connectivity,
       _now = now ?? DateTime.now;

  /// How often the screen reads a running job's status.
  static const Duration pollInterval = Duration(seconds: 2);

  /// The server codes the screen's failure reasons come from.
  static const String folderMissingCode = 'folder_missing';
  static const String noNetworkCode = 'no_network';
  static const String diskFullCode = 'disk_full';
  static const String serverErrorCode = 'server_error';

  final ExportService _exports;
  final ImportService _imports;
  final BackupSettingsStorage _settings;
  final BackupCapabilitiesService _capabilities;
  final ConnectivityState _connectivity;
  final DateTime Function() _now;

  final Rxn<ExportJob> job = Rxn<ExportJob>();
  final RxBool starting = false.obs;
  final RxBool cancelling = false.obs;
  final RxBool pickingFolder = false.obs;
  final RxBool usingFolder = false.obs;
  final RxBool pickingFile = false.obs;
  final RxBool settingDaily = false.obs;
  final RxBool restoreOpen = false.obs;
  final Rxn<RestoreTarget> pendingRestore = Rxn<RestoreTarget>();
  final RxBool uploading = false.obs;
  final Rxn<ImportResult> importResult = Rxn<ImportResult>();
  final Rxn<RestoreTarget> restoredFrom = Rxn<RestoreTarget>();
  final RxBool justCompleted = false.obs;
  final RxBool savingCopy = false.obs;
  final RxBool savedCopy = false.obs;

  final Rxn<Object> _startError = Rxn<Object>();
  final Rxn<Object> _cancelError = Rxn<Object>();
  final Rxn<Object> _statusError = Rxn<Object>();
  final Rxn<Object> _uploadError = Rxn<Object>();
  final Rxn<Object> _saveCopyError = Rxn<Object>();
  final Rxn<Object> _scheduleError = Rxn<Object>();
  final Rxn<Object> _switchError = Rxn<Object>();
  final Rxn<Object> _folderError = Rxn<Object>();

  int _loadToken = 0;
  int _cancelToken = 0;
  int _pollToken = 0;
  int _uploadToken = 0;
  int _saveToken = 0;
  int _filePickToken = 0;
  int _folderPickToken = 0;
  bool _polling = false;
  bool _closed = false;
  Timer? _pollTimer;
  String? _watchedJobId;
  Uint8List? _restoreBytes;
  StreamSubscription<bool>? _offlineSub;
  bool? _pendingDaily;

  /// The job whose packed copy this phone already wrote, so [ready] does not
  /// come back once the done screen is dismissed.
  String? _writtenJobId;

  /// The job a start or poll this session reported ready. A ready job read
  /// from storage at startup is not new, so it does not show [ready].
  String? _packedJobId;

  /// Runs the schedule and folder changes one at a time, in the order asked.
  Future<void> _scheduleTail = Future<void>.value();

  @override
  void onInit() {
    super.onInit();
    _offlineSub = _connectivity.offline.listen(_onConnectivity);
    unawaited(load());
  }

  @override
  void onClose() {
    _closed = true;
    _loadToken++;
    _cancelToken++;
    _uploadToken++;
    _saveToken++;
    _filePickToken++;
    _folderPickToken++;
    _stopPolling();
    unawaited(_offlineSub?.cancel());
    super.onClose();
  }

  // ---------------------------------------------------------------- reading

  /// Reads the stored job's status. A reply for a job that is no longer the
  /// stored one is dropped, and only the newest read is applied. A failure
  /// keeps the last job drawn and marks the page failed, except offline, which
  /// the offline state explains.
  ///
  /// It does nothing while a start or a cancel is in flight, so it never
  /// overtakes either.
  Future<void> load() async {
    if (starting.value || cancelling.value) return;
    final token = ++_loadToken;
    _statusError.value = null;
    final jobId = _settings.jobId.value;
    if (jobId == null) {
      job.value = null;
      return;
    }
    try {
      final loaded = await _exports.status(jobId);
      if (_closed || token != _loadToken) return;
      if (_settings.jobId.value != jobId) return;
      _apply(loaded);
      if (loaded.isRunning) _watch(loaded.jobId);
    } on ApiException catch (error) {
      if (_closed || token != _loadToken) return;
      _statusError.value = error;
      AppLogger.instance.log(
        'Backup status failed',
        tag: 'backup',
        error: error,
      );
    } catch (error) {
      if (_closed || token != _loadToken) return;
      _statusError.value = error;
    }
  }

  // ---------------------------------------------------------------- actions

  /// Starts the daily copy. A second tap while a start is in flight or a job
  /// is running does nothing. The job id is stored only after the POST
  /// returns, so a failed POST leaves the previous job in place.
  ///
  /// A ready server job is not a saved copy: it shows as [ready] until the
  /// phone writes it.
  Future<void> startBackup() async {
    if (starting.value || cancelling.value || job.value?.isRunning == true) {
      return;
    }
    final token = ++_loadToken;
    _stopPolling();
    _watchedJobId = null;
    _startError.value = null;
    justCompleted.value = false;
    starting.value = true;
    try {
      final started = await _exports.startDaily();
      if (_closed || token != _loadToken) return;
      await _settings.setJobId(started.jobId);
      if (_closed || token != _loadToken) return;
      _apply(started);
      if (started.isRunning) {
        _watch(started.jobId);
      } else if (started.isReady) {
        _packedJobId = started.jobId;
      }
    } on ApiException catch (error) {
      if (token != _loadToken) return;
      _startError.value = error;
      AppLogger.instance.log(
        'Backup start failed',
        tag: 'backup',
        error: error,
      );
    } catch (error) {
      if (token != _loadToken) return;
      _startError.value = error;
    } finally {
      if (token == _loadToken) starting.value = false;
    }
  }

  /// Stops a running job. A second tap while the first cancel is in flight
  /// does nothing, and no status read starts while it runs: every read begun
  /// before the cancel settles is dropped. A failure keeps the running state,
  /// sets [cancelError] and starts polling again.
  Future<void> cancel() async {
    final running = job.value;
    if (running == null || !running.isRunning) return;
    if (starting.value || cancelling.value) return;
    final jobId = running.jobId;
    final token = ++_cancelToken;
    _stopPolling();
    _cancelError.value = null;
    cancelling.value = true;
    try {
      final stopped = await _exports.cancel(jobId);
      if (_closed || token != _cancelToken) return;
      if (_settings.jobId.value != jobId) return;
      _apply(stopped);
      _watchedJobId = null;
      _packedJobId = null;
    } catch (error) {
      if (_closed || token != _cancelToken) return;
      _cancelError.value = error;
      if (job.value?.isRunning == true) _watch(jobId);
      AppLogger.instance.log(
        'Backup cancel failed',
        tag: 'backup',
        error: error,
      );
    } finally {
      if (token == _cancelToken) cancelling.value = false;
    }
  }

  /// The failed banner's Retry: a failed start sends the same POST again, a
  /// failed status read reads the stored job again.
  Future<void> retry() async {
    if (_statusError.value != null && _startError.value == null) {
      await load();
      return;
    }
    await startBackup();
  }

  /// The action banner's Retry: reopens the folder picker, sends the daily
  /// switch again with the value that failed, or saves the copy again.
  void retryAction() {
    switch (failedAction) {
      case BackupFailedAction.folder:
        openFolderPicker();
      case BackupFailedAction.daily:
        unawaited(setDaily(_pendingDaily ?? !daily));
      case BackupFailedAction.saveCopy:
        unawaited(saveCopy());
      case null:
        break;
    }
  }

  /// Changes the daily switch: the phone's schedule first, then the stored
  /// switch, and the schedule is rolled back when the write fails.
  ///
  /// The operation is claimed before its first await, so a second tap while
  /// it runs does nothing. Folder changes share the same queue, so a folder
  /// refresh never runs against a switch value that is being turned off.
  Future<void> setDaily(bool value) async {
    if (settingDaily.value) return;
    if (daily == value) return;
    settingDaily.value = true;
    _pendingDaily = value;
    _switchError.value = null;
    _scheduleError.value = null;
    try {
      await _serial(() => _applyDaily(value));
    } finally {
      settingDaily.value = false;
      if (_switchError.value == null && _scheduleError.value == null) {
        _pendingDaily = null;
      }
    }
  }

  Future<void> _applyDaily(bool value) async {
    if (_settings.daily.value == value) return;
    try {
      await _capabilities.scheduleDaily(enabled: value);
    } catch (error) {
      _scheduleError.value = error;
      return;
    }
    try {
      await _settings.setDaily(value);
    } catch (error) {
      _switchError.value = error;
      try {
        await _capabilities.scheduleDaily(enabled: !value);
      } catch (rollback) {
        _scheduleError.value = rollback;
      }
    }
  }

  /// Opens the folder sheet. OpenPencil draws it over the usual screen.
  void openFolderPicker() {
    if (uploading.value || usingFolder.value) return;
    _folderError.value = null;
    _folderPickToken++;
    pickingFolder.value = true;
  }

  void cancelFolderPicker() {
    pickingFolder.value = false;
    _folderPickToken++;
  }

  /// Stores the folder the phone's picker returns, then refreshes the daily
  /// schedule when the switch is still on. A pick that finishes after the
  /// sheet was dismissed or another pick started is ignored, and a second tap
  /// while one runs does nothing.
  Future<void> useFolder() async {
    if (usingFolder.value) return;
    final token = _folderPickToken;
    usingFolder.value = true;
    _folderError.value = null;
    try {
      final picked = await _capabilities.pickFolder();
      if (_closed || token != _folderPickToken) return;
      await _serial(() async {
        // A newer pick started while this one waited its turn.
        if (_closed || token != _folderPickToken) return;
        await _settings.setFolder(picked.path);
        if (_settings.daily.value) await _registerSchedule();
      });
      if (_closed || token != _folderPickToken) return;
      pickingFolder.value = false;
    } catch (error) {
      if (_closed || token != _folderPickToken) return;
      // The sheet closes so the page's action banner, with its Retry, shows.
      pickingFolder.value = false;
      _folderError.value = error;
    } finally {
      usingFolder.value = false;
    }
  }

  /// Writes the newest copy to the phone through the share sheet. The copy is
  /// downloaded first, then handed over. Only a completed write sets
  /// [savedCopy] and the done state; a failure keeps the page with its error.
  /// A second tap while one runs does nothing.
  Future<void> saveCopy() async {
    if (savingCopy.value) return;
    final newest = lastCopy;
    if (newest == null) return;
    _saveCopyError.value = null;
    savedCopy.value = false;
    savingCopy.value = true;
    final token = ++_saveToken;
    try {
      final zip = await _capabilities.downloadCopy(copy: newest);
      if (_closed || token != _saveToken) return;
      final status = await _capabilities.saveCopy(zip: zip);
      if (_closed || token != _saveToken) return;
      savedCopy.value = status.saved;
      if (status.saved) {
        justCompleted.value = true;
        _writtenJobId = job.value?.jobId;
      }
    } catch (error) {
      if (_closed || token != _saveToken) return;
      _saveCopyError.value = error;
    } finally {
      if (token == _saveToken) savingCopy.value = false;
    }
  }

  // ----------------------------------------------------------------- restore

  void openRestore() {
    if (pendingRestore.value != null || uploading.value) return;
    _uploadError.value = null;
    restoreOpen.value = true;
  }

  void closeRestore() {
    if (uploading.value) return;
    restoreOpen.value = false;
    _uploadError.value = null;
    _filePickToken++;
  }

  /// Picks a copy from the history and shows its confirm. The zip is
  /// downloaded when the restore is confirmed.
  void selectCopy(ExportRun run) {
    if (uploading.value) return;
    _uploadError.value = null;
    _restoreBytes = null;
    _filePickToken++;
    pickingFile.value = false;
    pendingRestore.value = RestoreTarget.copy(run);
    restoreOpen.value = false;
  }

  /// Picks a zip from the phone and shows its confirm. A pick that finishes
  /// after another target was chosen is ignored, and a second tap while one
  /// runs does nothing.
  Future<void> selectFile() async {
    if (uploading.value || pickingFile.value) return;
    final token = ++_filePickToken;
    pickingFile.value = true;
    _uploadError.value = null;
    try {
      final zip = await _capabilities.pickRestoreFile();
      if (_closed || token != _filePickToken) return;
      _restoreBytes = zip.bytes;
      pendingRestore.value = RestoreTarget.file(zip);
      restoreOpen.value = false;
    } catch (error) {
      if (_closed || token != _filePickToken) return;
      _uploadError.value = error;
    } finally {
      if (token == _filePickToken) pickingFile.value = false;
    }
  }

  /// Closes the confirm and leaves the history open.
  void cancelRestore() {
    if (uploading.value) return;
    pendingRestore.value = null;
    _restoreBytes = null;
    _uploadError.value = null;
    restoreOpen.value = true;
  }

  /// Uploads the picked copy once. A second tap while uploading does nothing.
  /// A listed copy downloads the copy the owner chose. A failure keeps the
  /// confirm sheet with the error, and Retry sends the same bytes again.
  Future<void> confirmRestore() async {
    if (uploading.value) return;
    final target = pendingRestore.value;
    if (target == null) return;
    _uploadError.value = null;
    uploading.value = true;
    final token = ++_uploadToken;
    try {
      var bytes = _restoreBytes;
      if (bytes == null) {
        final copy = target.run;
        if (copy == null) return;
        final zip = await _capabilities.downloadCopy(copy: copy);
        if (_closed || token != _uploadToken) return;
        bytes = zip.bytes;
        _restoreBytes = bytes;
      }
      final result = await _imports.uploadZip(bytes);
      if (_closed || token != _uploadToken) return;
      importResult.value = result;
      restoredFrom.value = target;
      pendingRestore.value = null;
      restoreOpen.value = false;
      _restoreBytes = null;
    } catch (error) {
      if (token != _uploadToken) return;
      _uploadError.value = error;
    } finally {
      if (token == _uploadToken) uploading.value = false;
    }
  }

  /// Leaves the restored screen.
  void dismissRestored() {
    importResult.value = null;
    restoredFrom.value = null;
  }

  /// Leaves the done screen.
  void dismissDone() {
    justCompleted.value = false;
  }

  // ----------------------------------------------------------------- polling

  /// Follows [jobId] until it stops running. The watched job is kept apart
  /// from the timer: while offline the timer pauses but the job stays
  /// watched, so a reconnect resumes it.
  void _watch(String jobId) {
    if (_watchedJobId != jobId) {
      _stopTimer();
      _pollToken++;
    }
    _watchedJobId = jobId;
    _startTimer();
  }

  /// Starts the timer for the watched job. Nothing starts while offline: the
  /// job stays watched, and a reconnect resumes it.
  void _startTimer() {
    final jobId = _watchedJobId;
    if (_closed || jobId == null || _pollTimer != null) return;
    if (_connectivity.offline.value) return;
    final token = _pollToken;
    _pollTimer = Timer.periodic(
      pollInterval,
      (_) => unawaited(_pollOnce(jobId, token)),
    );
  }

  void _stopTimer() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  /// Stops the timer and drops every read begun for it.
  void _stopPolling() {
    _stopTimer();
    _pollToken++;
  }

  Future<void> _pollOnce(String jobId, int token) async {
    if (_closed || _polling) return;
    if (_watchedJobId != jobId) return;
    if (_connectivity.offline.value) {
      _stopTimer();
      return;
    }
    if (_settings.jobId.value != jobId) return;
    _polling = true;
    try {
      final reply = await _exports.status(jobId);
      if (_closed || token != _pollToken) return;
      if (_watchedJobId != jobId || _settings.jobId.value != jobId) return;
      if (reply.jobId != jobId) return;
      _apply(reply);
      if (!reply.isRunning) {
        _stopPolling();
        _watchedJobId = null;
        if (reply.isReady) _packedJobId = reply.jobId;
      }
    } catch (error) {
      if (_closed || token != _pollToken) return;
      _statusError.value = error;
      _stopPolling();
      _watchedJobId = null;
      AppLogger.instance.log('Backup poll failed', tag: 'backup', error: error);
    } finally {
      _polling = false;
    }
  }

  void _onConnectivity(bool offline) {
    if (_closed) return;
    if (offline) {
      _stopTimer();
      return;
    }
    if (starting.value || cancelling.value) return;
    final jobId = _watchedJobId;
    if (jobId != null) {
      _startTimer();
      unawaited(_pollOnce(jobId, _pollToken));
      return;
    }
    if (_statusError.value != null) unawaited(load());
  }

  void _apply(ExportJob loaded) {
    if (loaded.jobId != job.value?.jobId) _writtenJobId = null;
    job.value = loaded;
    _statusError.value = null;
  }

  Future<void> _registerSchedule() async {
    try {
      await _capabilities.scheduleDaily(enabled: true);
    } catch (error) {
      _scheduleError.value = error;
    }
  }

  /// Runs [op] after every schedule or folder change asked before it.
  Future<void> _serial(Future<void> Function() op) {
    final next = _scheduleTail.then((_) => op());
    _scheduleTail = next.then((_) {}, onError: (Object _) {});
    return next;
  }

  // ------------------------------------------------------------------ state

  /// The state OpenPencil draws, in the documented priority order.
  BackupPageState get pageState {
    if (importResult.value != null) return BackupPageState.restored;
    if (pendingRestore.value != null) return BackupPageState.restoreConfirm;
    if (restoreOpen.value) return BackupPageState.restoreList;
    if (_requestFailed) return BackupPageState.failed;
    if (offline && isRunning) return BackupPageState.offline;
    if (isRunning) return BackupPageState.running;
    if (justCompleted.value) return BackupPageState.done;
    if (pickingFolder.value) return BackupPageState.chooseFolder;
    if (_runFailed) return BackupPageState.failed;
    if (ready) return BackupPageState.ready;
    if (offline) return BackupPageState.offline;
    if (!daily && !hasCopies) return BackupPageState.firstUse;
    return BackupPageState.on;
  }

  /// True while a start request is in flight or the job packs its zip.
  bool get isRunning => starting.value || job.value?.isRunning == true;

  /// True when a start or poll this session packed the zip and this phone has
  /// not written it.
  bool get ready => job.value?.isReady == true &&
      _packedJobId == job.value?.jobId &&
      _writtenJobId != job.value?.jobId;

  /// True when the phone is showing saved labels after a network failure.
  bool get offline => _connectivity.offline.value;

  /// True when the daily copy is on.
  bool get daily => _settings.daily.value;

  /// The folder the owner chose; null until one is picked.
  String? get folder => _settings.folder.value;

  bool get hasFolder => folder != null && folder!.trim().isNotEmpty;

  bool get hasCopies => savedCount > 0;

  /// The header's main word follows the switch and the copy history; the view
  /// picks the word, this only says which case it is.
  bool get firstUse => !daily && !hasCopies;

  /// The copy just finished this session, until dismissed.
  bool get done => justCompleted.value;

  /// True when a request failed or the last run failed. A cancelled run is
  /// not a failure.
  bool get failed => _requestFailed || _runFailed;

  bool get _requestFailed =>
      _startError.value != null || (_statusError.value != null && !offline);

  bool get _runFailed {
    final current = job.value;
    if (current?.isFailed == true && current?.error != ExportJob.cancelledCode) {
      return true;
    }
    final run = lastRun;
    return run != null && !run.ok && run.errorCode != ExportJob.cancelledCode;
  }

  /// Why the failed state shows, for the view's one-line reason.
  BackupFailure? get failure {
    final error = _startError.value;
    if (error != null) return _failureFromError(error);
    final status = _statusError.value;
    if (status != null && !offline) return _failureFromError(status);
    final current = job.value;
    if (current?.isFailed == true) return _failureFromCode(current!.error);
    final run = lastRun;
    if (run != null && !run.ok) return _failureFromCode(run.errorCode);
    return null;
  }

  BackupFailure? _failureFromError(Object error) {
    if (error is CapabilityUnavailable) return BackupFailure.unavailable;
    if (error is ApiException) return BackupFailure.server;
    return BackupFailure.network;
  }

  BackupFailure? _failureFromCode(String? code) => switch (code) {
    folderMissingCode => BackupFailure.folderMissing,
    noNetworkCode => BackupFailure.network,
    diskFullCode => BackupFailure.noSpace,
    serverErrorCode => BackupFailure.server,
    ExportJob.cancelledCode => null,
    _ => BackupFailure.writeFailed,
  };

  /// The loaded job, for the view's own formatting.
  ExportJob? get currentJob => job.value;

  List<String> get tables => job.value?.tables ?? const [];

  int get percent => job.value?.percent ?? 0;

  int get tableCount => job.value?.tableCount ?? 0;

  int get packedTables => job.value?.packedTables ?? 0;

  List<ExportRun> get copies => job.value?.copies ?? const [];

  int get savedCount => job.value?.savedCount ?? 0;

  int get missedCount => job.value?.missedCount ?? 0;

  ExportRun? get lastCopy => job.value?.lastCopy;

  ExportRun? get lastRun => job.value?.lastRun;

  String? get lastCopyFileName => job.value?.lastCopyFileName;

  int? get lastCopyBytes => job.value?.lastCopyBytes;

  DateTime? get lastCopyAt => lastCopy?.at;

  DateTime? get lastRunAt => lastRun?.at;

  /// The clock the page reads, so the 30-day grid ends on today.
  DateTime get now => _now();

  int get dailyHour => BackupSchedule.dailyHour;

  int get keepCopies => BackupSchedule.keepCopies;

  Object? get startError => _startError.value;

  Object? get cancelError => _cancelError.value;

  Object? get statusError => _statusError.value;

  Object? get uploadError => _uploadError.value;

  Object? get saveCopyError => _saveCopyError.value;

  Object? get scheduleError => _scheduleError.value;

  Object? get switchError => _switchError.value;

  Object? get folderError => _folderError.value;

  /// The failed action the page's banner retries, in the order it shows.
  BackupFailedAction? get failedAction {
    if (_folderError.value != null) return BackupFailedAction.folder;
    if (_switchError.value != null || _scheduleError.value != null) {
      return BackupFailedAction.daily;
    }
    if (_saveCopyError.value != null) return BackupFailedAction.saveCopy;
    return null;
  }

  /// The failed action's error, for the banner's reason line.
  Object? get actionError => switch (failedAction) {
    BackupFailedAction.folder => _folderError.value,
    BackupFailedAction.daily => _switchError.value ?? _scheduleError.value,
    BackupFailedAction.saveCopy => _saveCopyError.value,
    null => null,
  };

  /// The schedule's error when the switch write failed and its rollback also
  /// failed, so the banner reports both.
  Object? get scheduleRollbackError =>
      _switchError.value == null ? null : _scheduleError.value;
}
