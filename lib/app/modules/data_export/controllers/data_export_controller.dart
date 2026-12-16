import 'dart:async';
import 'dart:typed_data';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/backup/backup_capabilities_service.dart';
import 'package:heliolytics/app/data/services/backup/export_service.dart';

/// The Data export states OpenPencil draws, in the order [DataExportController.state]
/// checks them.
enum DataExportState {
  offline,
  customRangeSheet,
  exporting,
  readyToShare,
  failed,
  rangePicker,
}

/// The range presets the picker offers. `custom` reads the days the owner
/// picked in the sheet; `all` reads from the first data day.
enum ExportRange { days7, days14, days30, days90, year1, all, custom }

/// Why a custom range cannot be used yet; null while [DataExportController.customRangeValid].
enum CustomRangeError { fromAfterTo, future, overOneYear }

/// Why saving or sharing the ready zip failed. The view turns this into copy.
enum ExportActionFailure { unavailable, failed }

/// You and settings, Data export: one export job for a chosen range, watched
/// until its zip is ready, then saved or shared through the phone.
///
/// The state OpenPencil draws, strongest first:
/// 1. [DataExportState.offline]: the phone is offline and no job runs.
/// 2. [DataExportState.customRangeSheet]: the custom range sheet is open.
/// 3. [DataExportState.exporting]: a start is in flight or the job runs.
/// 4. [DataExportState.readyToShare]: the job packed its zip.
/// 5. [DataExportState.failed]: the job failed, or a start or poll threw.
/// 6. [DataExportState.rangePicker]: nothing is running.
class DataExportController extends GetxController {
  DataExportController({
    required ExportService exports,
    required BackupCapabilitiesService capabilities,
    required ConnectivityState connectivity,
    DateTime Function()? now,
  }) : _exports = exports,
       _capabilities = capabilities,
       _connectivity = connectivity,
       _now = now ?? DateTime.now;

  /// How often the screen reads a running job's status.
  static const Duration pollInterval = Duration(seconds: 2);

  final ExportService _exports;
  final BackupCapabilitiesService _capabilities;
  final ConnectivityState _connectivity;
  final DateTime Function() _now;

  final Rx<ExportRange> range = ExportRange.days30.obs;
  final RxString customFrom = ''.obs;
  final RxString customTo = ''.obs;
  final RxBool customSheetOpen = false.obs;
  final Rxn<ExportJob> job = Rxn<ExportJob>();
  final RxBool starting = false.obs;
  final RxBool cancelling = false.obs;
  final RxBool saving = false.obs;
  final RxBool sharing = false.obs;
  final RxBool saved = false.obs;
  final RxBool cancelFailed = false.obs;
  final Rxn<ExportActionFailure> actionFailure = Rxn<ExportActionFailure>();
  final Rxn<Uint8List> shareZip = Rxn<Uint8List>();

  final Rxn<Object> _startError = Rxn<Object>();
  final Rxn<Object> _statusError = Rxn<Object>();

  int _loadToken = 0;
  int _cancelToken = 0;
  int _pollToken = 0;
  int _actionToken = 0;
  bool _polling = false;
  bool _closed = false;
  Timer? _pollTimer;
  String? _watchedJobId;
  StreamSubscription<bool>? _offlineSub;

  @override
  void onInit() {
    super.onInit();
    _offlineSub = _connectivity.offline.listen((_) => update());
  }

  @override
  void onClose() {
    _closed = true;
    _loadToken++;
    _cancelToken++;
    _actionToken++;
    _stopPolling();
    unawaited(_offlineSub?.cancel());
    super.onClose();
  }

  // ------------------------------------------------------------------ range

  /// The first day of the chosen range.
  String get from {
    final to = this.to;
    return switch (range.value) {
      ExportRange.days7 => shiftDayKey(to, -6),
      ExportRange.days14 => shiftDayKey(to, -13),
      ExportRange.days30 => shiftDayKey(to, -29),
      ExportRange.days90 => shiftDayKey(to, -89),
      ExportRange.year1 => shiftDayKey(to, -364),
      ExportRange.all => '2000-01-01',
      ExportRange.custom => customFrom.value,
    };
  }

  /// The last day of the chosen range: today in IST, or the custom end.
  String get to => range.value == ExportRange.custom
      ? customTo.value
      : todayDayKey(now: _now());

  /// How many IST days the chosen range holds, both ends included.
  int get rangeDays => _inclusiveDays(from, to);

  int _inclusiveDays(String from, String to) {
    try {
      return dayKeyToDate(to).difference(dayKeyToDate(from)).inDays + 1;
    } on FormatException {
      return 0;
    }
  }

  // ------------------------------------------------------------ custom range

  /// Opens the custom range sheet, starting from the current range.
  void openCustomRange() {
    customFrom.value = from;
    customTo.value = to;
    customSheetOpen.value = true;
  }

  void setCustomFrom(String dayKey) => customFrom.value = dayKey;

  void setCustomTo(String dayKey) => customTo.value = dayKey;

  /// Why the custom days cannot be used; null when they can.
  CustomRangeError? get customRangeError {
    if (customFrom.value.compareTo(customTo.value) > 0) {
      return CustomRangeError.fromAfterTo;
    }
    if (customTo.value.compareTo(todayDayKey(now: _now())) > 0) {
      return CustomRangeError.future;
    }
    if (_inclusiveDays(customFrom.value, customTo.value) > 366) {
      return CustomRangeError.overOneYear;
    }
    return null;
  }

  bool get customRangeValid => customRangeError == null;

  /// Keeps the custom days as the range and closes the sheet. An invalid
  /// range applies nothing and stays open.
  void useCustomRange() {
    if (!customRangeValid) return;
    range.value = ExportRange.custom;
    customSheetOpen.value = false;
  }

  void closeCustomRange() => customSheetOpen.value = false;

  // ------------------------------------------------------------------ export

  /// Starts the export for the chosen range and polls it. A second call
  /// while a start is in flight or a job runs does nothing, and a stale
  /// reply from an older export is dropped. Retry after a failure re-sends
  /// the same from and to: a job whose status poll failed is no longer
  /// running for this guard, even though its last reply still reads running.
  /// A failed start keeps the failed state drawn.
  Future<void> export() async {
    if (starting.value) return;
    if (job.value?.isRunning == true && !requestFailed) return;
    final token = ++_loadToken;
    _stopPolling();
    _watchedJobId = null;
    _startError.value = null;
    _statusError.value = null;
    cancelFailed.value = false;
    actionFailure.value = null;
    saved.value = false;
    starting.value = true;
    try {
      final started = await _exports.startRange(from: from, to: to);
      if (_closed || token != _loadToken) return;
      job.value = started;
      if (started.isRunning) {
        _watch(started.jobId);
      } else {
        _stopPolling();
      }
    } catch (error) {
      if (_closed || token != _loadToken) return;
      _startError.value = error;
      AppLogger.instance.log(
        'Data export start failed',
        tag: 'data-export',
        error: error,
      );
    } finally {
      if (token == _loadToken) starting.value = false;
    }
  }

  /// Stops the running job once and returns to the range picker. A failure
  /// keeps the job running, sets [cancelFailed] and resumes polling.
  Future<void> cancel() async {
    final running = job.value;
    if (running == null || !running.isRunning) return;
    if (starting.value || cancelling.value) return;
    _loadToken++;
    final jobId = running.jobId;
    final token = ++_cancelToken;
    _stopPolling();
    cancelFailed.value = false;
    cancelling.value = true;
    try {
      final stopped = await _exports.cancel(jobId);
      if (_closed || token != _cancelToken) return;
      if (job.value?.jobId != jobId) return;
      _stopPolling();
      _watchedJobId = null;
      job.value = stopped;
    } catch (error) {
      if (_closed || token != _cancelToken) return;
      cancelFailed.value = true;
      if (job.value?.isRunning == true) _watch(jobId);
      AppLogger.instance.log(
        'Data export cancel failed',
        tag: 'data-export',
        error: error,
      );
    } finally {
      if (token == _cancelToken) cancelling.value = false;
    }
  }

  // -------------------------------------------------------------- save/share

  /// Downloads the ready zip and saves it to the phone. Only a completed
  /// save sets [saved]; a capability the phone lacks sets [actionFailure]
  /// to unavailable, any other error to failed.
  Future<void> save() async {
    if (saving.value) return;
    saving.value = true;
    final token = ++_actionToken;
    actionFailure.value = null;
    saved.value = false;
    try {
      final zip = await _capabilities.downloadCopy();
      if (_closed || token != _actionToken) return;
      final status = await _capabilities.saveCopy(zip: zip);
      if (_closed || token != _actionToken) return;
      saved.value = status.saved;
    } catch (error) {
      if (_closed || token != _actionToken) return;
      actionFailure.value = error is CapabilityUnavailable
          ? ExportActionFailure.unavailable
          : ExportActionFailure.failed;
    } finally {
      if (token == _actionToken) saving.value = false;
    }
  }

  /// Downloads the ready zip and keeps its bytes in [shareZip] for the view
  /// to hand to the share sheet. A capability the phone lacks sets
  /// [actionFailure] to unavailable, any other error to failed.
  Future<void> share() async {
    if (sharing.value) return;
    sharing.value = true;
    final token = ++_actionToken;
    actionFailure.value = null;
    try {
      final zip = await _capabilities.downloadCopy();
      if (_closed || token != _actionToken) return;
      shareZip.value = zip.bytes;
    } catch (error) {
      if (_closed || token != _actionToken) return;
      actionFailure.value = error is CapabilityUnavailable
          ? ExportActionFailure.unavailable
          : ExportActionFailure.failed;
    } finally {
      if (token == _actionToken) sharing.value = false;
    }
  }

  // ----------------------------------------------------------------- polling

  void _watch(String jobId) {
    if (_watchedJobId != jobId) {
      _stopTimer();
      _pollToken++;
    }
    _watchedJobId = jobId;
    _startTimer();
  }

  void _startTimer() {
    final jobId = _watchedJobId;
    if (_closed || jobId == null || _pollTimer != null) return;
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
    _polling = true;
    try {
      final reply = await _exports.status(jobId);
      if (_closed || token != _pollToken) return;
      if (_watchedJobId != jobId || reply.jobId != jobId) return;
      job.value = reply;
      _statusError.value = null;
      if (!reply.isRunning) {
        _stopPolling();
        _watchedJobId = null;
      }
    } catch (error) {
      if (_closed || token != _pollToken) return;
      _statusError.value = error;
      _stopPolling();
      _watchedJobId = null;
      AppLogger.instance.log(
        'Data export poll failed',
        tag: 'data-export',
        error: error,
      );
    } finally {
      _polling = false;
    }
  }

  // ------------------------------------------------------------------- state

  /// The state OpenPencil draws, in the documented priority order.
  DataExportState get state {
    if (offline && !isRunning) return DataExportState.offline;
    if (customSheetOpen.value) return DataExportState.customRangeSheet;
    if (_startError.value != null || _statusError.value != null) {
      return DataExportState.failed;
    }
    if (isRunning) return DataExportState.exporting;
    if (job.value?.isReady == true) return DataExportState.readyToShare;
    if (job.value?.isFailed == true &&
        job.value?.error != ExportJob.cancelledCode) {
      return DataExportState.failed;
    }
    return DataExportState.rangePicker;
  }

  /// True when the last start or status request failed. A poll failure
  /// stops watching the job, so its last reply no longer counts as running.
  bool get requestFailed =>
      _startError.value != null || _statusError.value != null;

  /// True while a start is in flight or the job packs its zip.
  bool get isRunning =>
      starting.value || (job.value?.isRunning == true && !requestFailed);

  /// True when the phone is offline.
  bool get offline => _connectivity.offline.value;

  /// The job the screen draws, for the view's own formatting.
  ExportJob? get currentJob => job.value;

  int? get sizeBytes => job.value?.sizeBytes;

  int get tableCount => job.value?.tableCount ?? 0;

  int get percent => job.value?.percent ?? 0;

  int get packedTables => job.value?.packedTables ?? 0;

  /// The clock the screen reads, so a preset ends on IST today.
  DateTime get now => _now();
}
