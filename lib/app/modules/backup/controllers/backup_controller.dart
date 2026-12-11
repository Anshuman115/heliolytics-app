import 'dart:async';
import 'dart:typed_data';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/backup_schedule.dart';
import 'package:heliolytics/app/data/models/backup_zip.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/models/import_result.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/backup/backup_capabilities_service.dart';
import 'package:heliolytics/app/data/services/backup/backup_settings_storage.dart';
import 'package:heliolytics/app/data/services/backup/export_service.dart';
import 'package:heliolytics/app/data/services/backup/import_service.dart';

/// The Backup states Pen draws, in the order [BackupController.pageState]
/// checks them.
enum BackupPageState {
  restored,
  restoreConfirm,
  restoreList,
  running,
  done,
  chooseFolder,
  failed,
  offline,
  firstUse,
  on,
}

/// Why a copy or a request failed, from the server's error code or the failed
/// request. The view turns this into Pen's one-line reason.
enum BackupFailure { folderMissing, noSpace, writeFailed, network, server }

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

  /// The bytes a picked file already holds; null for a listed copy until it
  /// is downloaded.
  Uint8List? get bytes => file?.bytes;
}

/// You and settings, Backup: the daily copy, its folder, the 30-day history,
/// the restore sheet and the folder picker.
///
/// The state Pen draws, strongest first:
/// 1. [BackupPageState.restored]: a restore just finished, until dismissed.
/// 2. [BackupPageState.restoreConfirm]: a copy is picked and waits for its
///    confirm.
/// 3. [BackupPageState.restoreList]: the restore list is open.
/// 4. [BackupPageState.failed]: a start or status request failed. It outranks
///    a running job because the screen no longer knows the job's progress.
/// 5. [BackupPageState.running]: a start request is in flight or the job runs.
/// 6. [BackupPageState.done]: a run this session just finished, until
///    dismissed.
/// 7. [BackupPageState.chooseFolder]: the folder sheet is open.
/// 8. [BackupPageState.failed]: the last run failed. A new run outranks it, so
///    its response clears the old failure.
/// 9. [BackupPageState.offline]: saved labels are showing offline.
/// 10. [BackupPageState.firstUse]: the daily copy is off and no copy exists.
/// 11. [BackupPageState.on]: the usual screen.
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
  static const String cancelledCode = 'cancelled';
  static const String folderMissingCode = 'folder_missing';
  static const String noNetworkCode = 'no_network';
  static const String diskFullCode = 'disk_full';

  final ExportService _exports;
  final ImportService _imports;
  final BackupSettingsStorage _settings;
  final BackupCapabilitiesService _capabilities;
  final ConnectivityState _connectivity;
  final DateTime Function() _now;

  final Rxn<ExportJob> job = Rxn<ExportJob>();
  final Rx<LoadStatus> jobStatus = LoadStatus.loading.obs;
  final RxBool starting = false.obs;
  final RxBool cancelling = false.obs;
  final RxBool pickingFolder = false.obs;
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
  int _pollToken = 0;
  int _uploadToken = 0;
  bool _polling = false;
  bool _closed = false;
  Timer? _pollTimer;
  String? _pollJobId;
  Uint8List? _restoreBytes;
  StreamSubscription<bool>? _offlineSub;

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
    _uploadToken++;
    _stopPolling();
    unawaited(_offlineSub?.cancel());
    super.onClose();
  }

  // ---------------------------------------------------------------- reading

  /// Reads the stored job's status. A reply for a job that is no longer the
  /// stored one is dropped. A failure keeps the last job drawn and marks the
  /// page failed, except offline, which the offline state explains.
  Future<void> load() async {
    if (starting.value) return;
    final token = ++_loadToken;
    _statusError.value = null;
    final jobId = _settings.jobId.value;
    if (jobId == null) {
      job.value = null;
      jobStatus.value = LoadStatus.ready;
      return;
    }
    jobStatus.value = LoadStatus.loading;
    try {
      final loaded = await _exports.status(jobId);
      if (_closed || token != _loadToken) return;
      if (_settings.jobId.value != jobId) return;
      _apply(loaded);
      if (loaded.isRunning) _startPolling(loaded.jobId);
    } on ApiException catch (error) {
      if (_closed || token != _loadToken) return;
      _statusError.value = error;
      jobStatus.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
      AppLogger.instance.log(
        'Backup status failed',
        tag: 'backup',
        error: error,
      );
    } catch (error) {
      if (_closed || token != _loadToken) return;
      _statusError.value = error;
      jobStatus.value = LoadStatus.failed;
    }
  }

  // ---------------------------------------------------------------- actions

  /// Starts the daily copy. A second tap while a start is in flight or a job
  /// is running does nothing. The job id is stored only after the POST
  /// returns, so a failed POST leaves the previous job in place.
  Future<void> startBackup() async {
    if (starting.value || job.value?.isRunning == true) return;
    final token = ++_loadToken;
    _stopPolling();
    _pollJobId = null;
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
        _startPolling(started.jobId);
      } else if (started.isReady) {
        justCompleted.value = true;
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
  /// does nothing. A failure keeps the running state, sets [cancelError] and
  /// starts polling again.
  Future<void> cancel() async {
    final running = job.value;
    if (running == null || !running.isRunning) return;
    if (starting.value || cancelling.value) return;
    final token = ++_loadToken;
    final jobId = running.jobId;
    _stopPolling();
    _cancelError.value = null;
    cancelling.value = true;
    try {
      final stopped = await _exports.cancel(jobId);
      if (_closed || token != _loadToken) return;
      if (_settings.jobId.value != jobId) return;
      _apply(stopped);
      _pollJobId = null;
    } catch (error) {
      if (token != _loadToken) return;
      _cancelError.value = error;
      if (job.value?.isRunning == true) _startPolling(jobId);
      AppLogger.instance.log(
        'Backup cancel failed',
        tag: 'backup',
        error: error,
      );
    } finally {
      if (token == _loadToken) cancelling.value = false;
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

  /// Writes the switch to the phone first, then asks the phone to register or
  /// clear the daily charging schedule. The drawn value is the storage value,
  /// so it changes only after the write.
  Future<void> setDaily(bool value) async {
    if (daily == value) return;
    _switchError.value = null;
    _scheduleError.value = null;
    if (value) {
      try {
        await _capabilities.scheduleDaily(enabled: true);
      } catch (error) {
        _scheduleError.value = error;
        return;
      }
      try {
        await _settings.setDaily(true);
      } catch (error) {
        _switchError.value = error;
        await _clearSchedule();
      }
      return;
    }
    try {
      await _capabilities.scheduleDaily(enabled: false);
    } catch (error) {
      _scheduleError.value = error;
      return;
    }
    try {
      await _settings.setDaily(false);
    } catch (error) {
      _switchError.value = error;
      await _registerSchedule();
    }
  }

  /// Opens the folder sheet. Pen draws it over the usual screen.
  void openFolderPicker() {
    if (uploading.value) return;
    _folderError.value = null;
    pickingFolder.value = true;
  }

  void cancelFolderPicker() {
    pickingFolder.value = false;
  }

  /// Stores the folder the phone's picker returns, then refreshes the daily
  /// schedule when the switch is on.
  Future<void> useFolder() async {
    _folderError.value = null;
    try {
      final picked = await _capabilities.pickFolder();
      if (_closed) return;
      await _settings.setFolder(picked.path);
      pickingFolder.value = false;
      if (daily) unawaited(_registerSchedule());
    } catch (error) {
      _folderError.value = error;
    }
  }

  /// Saves the newest copy through the share sheet.
  Future<void> saveCopy() async {
    if (savingCopy.value || job.value == null) return;
    _saveCopyError.value = null;
    savedCopy.value = false;
    savingCopy.value = true;
    try {
      final status = await _capabilities.saveCopy();
      savedCopy.value = status.saved;
    } catch (error) {
      _saveCopyError.value = error;
    } finally {
      savingCopy.value = false;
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
  }

  /// Picks a copy from the history and shows its confirm. The zip is
  /// downloaded when the restore is confirmed.
  void selectCopy(ExportRun run) {
    if (uploading.value) return;
    _uploadError.value = null;
    _restoreBytes = null;
    pendingRestore.value = RestoreTarget.copy(run);
    restoreOpen.value = false;
  }

  /// Picks a zip from the phone and shows its confirm.
  Future<void> selectFile() async {
    if (uploading.value) return;
    _uploadError.value = null;
    try {
      final zip = await _capabilities.pickRestoreFile();
      if (_closed) return;
      _restoreBytes = zip.bytes;
      pendingRestore.value = RestoreTarget.file(zip);
      restoreOpen.value = false;
    } catch (error) {
      _uploadError.value = error;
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
  /// A failure keeps the confirm sheet with the error, and Retry sends the
  /// same bytes again.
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
        final zip = await _capabilities.downloadCopy();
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

  void _startPolling(String jobId) {
    if (_closed || _connectivity.offline.value) return;
    if (_pollJobId == jobId && _pollTimer != null) return;
    _stopPolling();
    _pollJobId = jobId;
    final token = _pollToken;
    _pollTimer = Timer.periodic(
      pollInterval,
      (_) => unawaited(_pollOnce(jobId, token)),
    );
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _pollToken++;
  }

  Future<void> _pollOnce(String jobId, int token) async {
    if (_closed || _polling) return;
    if (_connectivity.offline.value) {
      _stopPolling();
      return;
    }
    if (_settings.jobId.value != jobId) {
      _stopPolling();
      return;
    }
    _polling = true;
    try {
      final reply = await _exports.status(jobId);
      if (_closed || token != _pollToken) return;
      if (_settings.jobId.value != jobId || reply.jobId != jobId) return;
      _apply(reply);
      if (!reply.isRunning) {
        _stopPolling();
        _pollJobId = null;
        if (reply.isReady) justCompleted.value = true;
      }
    } catch (error) {
      if (_closed || token != _pollToken) return;
      _statusError.value = error;
      jobStatus.value = LoadStatus.failed;
      _stopPolling();
      _pollJobId = null;
      AppLogger.instance.log('Backup poll failed', tag: 'backup', error: error);
    } finally {
      _polling = false;
    }
  }

  void _onConnectivity(bool offline) {
    if (_closed) return;
    if (offline) {
      _stopPolling();
      return;
    }
    if (starting.value) return;
    final jobId = _pollJobId;
    if (jobId != null && job.value?.isRunning == true) {
      _startPolling(jobId);
      unawaited(_pollOnce(jobId, _pollToken));
      return;
    }
    if (_statusError.value != null) unawaited(load());
  }

  void _apply(ExportJob loaded) {
    job.value = loaded;
    jobStatus.value = LoadStatus.ready;
    _statusError.value = null;
  }

  Future<void> _registerSchedule() async {
    try {
      await _capabilities.scheduleDaily(enabled: true);
    } catch (error) {
      _scheduleError.value = error;
    }
  }

  Future<void> _clearSchedule() async {
    try {
      await _capabilities.scheduleDaily(enabled: false);
    } catch (error) {
      _scheduleError.value = error;
    }
  }

  // ------------------------------------------------------------------ state

  /// The state Pen draws, in the documented priority order.
  BackupPageState get pageState {
    if (importResult.value != null) return BackupPageState.restored;
    if (pendingRestore.value != null) return BackupPageState.restoreConfirm;
    if (restoreOpen.value) return BackupPageState.restoreList;
    if (_requestFailed) return BackupPageState.failed;
    if (isRunning) return BackupPageState.running;
    if (justCompleted.value) return BackupPageState.done;
    if (pickingFolder.value) return BackupPageState.chooseFolder;
    if (_runFailed) return BackupPageState.failed;
    if (offline) return BackupPageState.offline;
    if (!daily && !hasCopies) return BackupPageState.firstUse;
    return BackupPageState.on;
  }

  /// True while a start request is in flight or the job packs its zip.
  bool get isRunning => starting.value || job.value?.isRunning == true;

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
    if (current?.isFailed == true && current?.error != cancelledCode) {
      return true;
    }
    final run = lastRun;
    return run != null && !run.ok && run.errorCode != cancelledCode;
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
    if (error is ApiException) return BackupFailure.server;
    return BackupFailure.network;
  }

  BackupFailure? _failureFromCode(String? code) => switch (code) {
    folderMissingCode => BackupFailure.folderMissing,
    noNetworkCode => BackupFailure.network,
    diskFullCode => BackupFailure.noSpace,
    cancelledCode => null,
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

  /// The next daily run on the phone's clock.
  DateTime get nextRunAt => BackupSchedule.nextRunAt(_now());

  int get dailyHour => BackupSchedule.dailyHour;

  int get keepCopies => BackupSchedule.keepCopies;

  int get historyDays => BackupSchedule.historyDays;

  Object? get startError => _startError.value;

  Object? get cancelError => _cancelError.value;

  Object? get statusError => _statusError.value;

  Object? get uploadError => _uploadError.value;

  Object? get saveCopyError => _saveCopyError.value;

  Object? get scheduleError => _scheduleError.value;

  Object? get switchError => _switchError.value;

  Object? get folderError => _folderError.value;
}
