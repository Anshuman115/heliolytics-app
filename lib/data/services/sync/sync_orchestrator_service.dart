import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:get/get.dart';

import 'package:heliolytics/core/utils/error_messages.dart';
import 'package:heliolytics/data/models/ingest_result.dart';
import 'package:heliolytics/data/models/sync_coverage.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/storage/sync_clocks_storage.dart';
import 'package:heliolytics/data/services/storage/sync_kinds_storage.dart';
import 'package:heliolytics/data/services/storage/upload_retry_storage.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/data/services/strap/health_config/health_config_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/link/strap_yielder.dart';
import 'package:heliolytics/data/services/sync/cloud_sync_repository.dart';
import 'package:heliolytics/data/services/sync/ingest_request_encoder.dart';
import 'package:heliolytics/data/services/sync/pending_upload.dart';
import 'package:heliolytics/data/services/sync/pending_upload_store.dart';
import 'package:heliolytics/data/services/sync/session_catalog.dart';
import 'package:heliolytics/data/services/sync/sync_committer.dart';
import 'package:heliolytics/data/services/sync/sync_fetcher.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/data/services/sync/sync_log.dart';
import 'package:heliolytics/data/services/sync/sync_payload.dart';
import 'package:heliolytics/data/services/sync/sync_payload_split.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/data/services/sync/sync_trace.dart';
import 'package:heliolytics/data/services/sync/sync_trace_vocabulary.dart';
import 'package:heliolytics/data/services/sync/sync_window.dart';
import 'package:heliolytics/data/services/sync/sync_window_plan.dart';
import 'package:heliolytics/data/services/sync/upload_backoff.dart';
import 'package:heliolytics/data/services/sync/upload_network_gate.dart';

/// Avoid reconnecting and re-uploading on every cold app launch. Manual sync
/// is never throttled and backend coverage remains the fetch authority.
const Duration autoSyncCooldown = Duration(minutes: 15);

const String _busyMessage = 'Wait for the current sync operation to finish';
const String _disconnectedMessage =
    'Strap disconnected during sync. Reconnect and retry.';
const String _noDataMessage =
    'No data could be read from the strap. Try again.';
const String _requestRejectedMessage =
    'The server rejected the upload and stored none of it. Sync again.';
const String _waitingForWifiMessage =
    'Wi-Fi only is on and the phone is on mobile data, so the upload waits '
    'for Wi-Fi.';
const String _afterSyncOffMessage =
    'Upload after sync is off, so the upload waits for Upload now.';
const String _notSavedMessage =
    'The upload could not be saved on this phone, so nothing was sent. '
    'Sync again.';
const String _otherAccountMessage =
    'The saved upload was prepared for another server, so it was '
    'not sent. It stays saved on this phone. Sync again to send the strap '
    'data to this one.';
const String _otherSessionMessage =
    'The server answered for another session. Retry the upload.';
const String _coverageUnavailableMessage =
    'Sync failed: the server coverage could not be read. Try again.';
const TypeFetchOutcome _disconnected = TypeFetchOutcome.disconnected;

/// The blocked code for bytes prepared for another server.
const String destinationChangedCode = 'destination_changed';

/// The blocked code when the server's 409 names no error code.
const String sessionConflictCode = 'session_conflict';

/// Runs strap syncs. Manual sync, auto-sync and first-time setup all go through
/// one run guard. The strap lease is held only for health settings and the BLE
/// fetch; the upload runs after it is released, and [run] reports the phase.
class SyncOrchestratorService extends GetxService {
  SyncOrchestratorService({
    required BandSessionService band,
    required AuthKeyStorage auth,
    required Future<HealthConfigSnapshot> Function(BandLink link)
    reconcileWithinSession,
    required Future<SyncCoverage> Function() fetchCoverage,
    required CloudSyncRepository Function() repository,
    required Future<void> Function() afterUpload,
    required PendingUploadStore pendingStore,
    SyncKindsStorage? kindsStorage,
    SyncClocksStorage? clocksStorage,
    UploadRetryStorage? retryStorage,
    IngestRequestEncoder? encoder,
    UploadNetworkGate? uploadGate,
    StrapYielder? alerts,
    DateTime Function()? now,
    Future<void> Function(Duration)? delay,
    math.Random? random,
    SyncTraceFactory? traceFactory,
  }) : _band = band,
       _auth = auth,
       _reconcileWithinSession = reconcileWithinSession,
       _fetchCoverage = fetchCoverage,
       _repository = repository,
       _afterUpload = afterUpload,
       _store = pendingStore,
       _kindsStorage = kindsStorage,
       _clocks = clocksStorage,
       _retryStorage = retryStorage,
       _encoder = encoder ?? IngestRequestEncoder(),
       _uploadGate = uploadGate,
       _alerts = alerts,
       _now = now ?? DateTime.now,
       _delay = delay ?? Future<void>.delayed,
       _random = random ?? math.Random(),
       _newTrace = traceFactory ?? SyncTrace.new {
    lastSyncDone.value = clocksStorage?.lastSyncDone;
    syncFailingSince.value = clocksStorage?.failingSince;
    // A due upload that was held for the connection resumes when the phone
    // reaches a usable network.
    if (uploadGate != null) {
      _connectionWorker = ever<UploadConnection?>(
        uploadGate.connection,
        _onConnectionChanged,
      );
    }
  }

  final BandSessionService _band;
  final AuthKeyStorage _auth;
  final Future<HealthConfigSnapshot> Function(BandLink link)
  _reconcileWithinSession;
  final Future<SyncCoverage> Function() _fetchCoverage;
  final CloudSyncRepository Function() _repository;
  final Future<void> Function() _afterUpload;
  final PendingUploadStore _store;

  /// Band alerts, which hold the strap while on and pause for the fetch;
  /// null when nothing does.
  final StrapYielder? _alerts;

  /// Where the last sync per kind is kept; null keeps it for this run only.
  final SyncKindsStorage? _kindsStorage;

  /// Where the whole-sync clocks and the saved upload's retry time are kept;
  /// null keeps them for this run only.
  final SyncClocksStorage? _clocks;
  final UploadRetryStorage? _retryStorage;
  final math.Random _random;
  final IngestRequestEncoder _encoder;

  /// Decides whether an upload may go over the connection the phone has;
  /// null sends whenever asked.
  final UploadNetworkGate? _uploadGate;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _delay;
  final SyncTraceFactory _newTrace;

  /// The run being traced; null outside a run.
  SyncTrace? _trace;

  /// A category the failing path knows better than the outcome alone.
  String? _traceReasonHint;

  /// At most one upload is held for a manual retry.
  PendingUpload? _held;

  PendingUpload? get _pending => _held;

  set _pending(PendingUpload? value) {
    _held = value;
    if (value == null) {
      _hold = null;
      _sendSentBytes = 0;
      _sendTotalBytes = 0;
      _cancelRetryTimer();
    }
    _publishPending();
  }

  /// The parts after [_pending], in send order.
  final List<PendingUpload> _queue = [];

  /// Uploads the server or the account guard blocked. Their bytes stay saved
  /// and are never sent again; a new sync fetches under a new session.
  final List<PendingUpload> _blocked = [];

  /// When the last run fetched and uploaded everything it should. A failed
  /// or partial run does not move it.
  final Rxn<DateTime> lastSyncDone = Rxn<DateTime>();

  /// When runs started failing; kept through repeated failures, cleared by
  /// the next full success.
  final Rxn<DateTime> syncFailingSince = Rxn<DateTime>();

  /// No automatic send of the pending upload before this time; null means no
  /// wait. Upload now and Sync now ignore it.
  final Rxn<DateTime> nextUploadTryAt = Rxn<DateTime>();

  /// Failed sends in a row for the pending upload; sets the backoff.
  int _uploadAttempts = 0;

  /// The one wake-up for [nextUploadTryAt]. It only ever resends the saved
  /// upload; it never reads the strap.
  Timer? _retryTimer;

  /// True while an automatic resend is being decided or sent, so a timer or
  /// connection wake-up never starts a second one.
  bool _autoResending = false;

  /// Why the pending upload waits by the owner's choices; null when it was
  /// not held. A send clears it.
  UploadHold? _hold;

  /// The one in-flight automatic request. A second cold-start or resume call
  /// joins it, and completes only when it does.
  Future<void>? _autoConnecting;

  /// Set once the service is closed; nothing is armed or sent after it.
  bool _closed = false;
  Worker? _connectionWorker;

  /// What the current send started with and how much the server confirmed.
  int _sendTotalBytes = 0;
  int _sendSentBytes = 0;

  /// The waiting parts and the bytes of the current send, for the Upload
  /// queue page. Read-only.
  final Rx<PendingUploadSummary> pendingSummary = Rx(PendingUploadSummary.none);

  void _publishPending() {
    final held = _held;
    DateTime? oldestAt;
    if (held != null) {
      for (final part in [held, ..._queue]) {
        final at = part.savedAt;
        if (at != null && (oldestAt == null || at.isBefore(oldestAt))) {
          oldestAt = at;
        }
      }
    }
    pendingSummary.value = PendingUploadSummary(
      parts: held == null ? 0 : 1 + _queue.length,
      items: held == null
          ? const []
          : [
              for (final part in [held, ..._queue])
                PendingPartSummary(
                  bytes: part.body.length,
                  savedAt: part.savedAt,
                ),
            ],
      bytes: held == null
          ? 0
          : held.body.length +
                _queue.fold<int>(0, (sum, part) => sum + part.body.length),
      sentBytes: held == null ? 0 : _sendSentBytes,
      totalBytes: held == null ? 0 : _sendTotalBytes,
      oldestAt: held == null ? null : oldestAt,
      blockedParts: _blocked.length,
      blockedBytes: _blocked.fold<int>(0, (sum, p) => sum + p.body.length),
      blockedCode: _blocked.isEmpty ? null : _blocked.last.blockedCode,
    );
  }

  bool _running = false;

  /// The one restore of the saved upload; every entry point awaits it.
  Future<void>? _restoring;

  /// The one in-flight manual request. A concurrent pull, tap or Retry joins
  /// it instead of starting a second run.
  Future<SyncRunOutcome>? _manualRequest;

  /// Set while a run is in flight, so a manual request waits for it and then
  /// checks the delta itself. Never two runs at once.
  Completer<void>? _activeRun;

  /// Armed while a manual request waits for Bluetooth. One ready signal starts
  /// the requested run; a dismissal cancels it.
  StreamSubscription<BandRadioState>? _radioResume;

  /// Orders every write to [_store], so a clear never overtakes the save it
  /// follows. It never completes with an error.
  Future<void> _storeChain = Future<void>.value();

  /// The current or last run. Busy UI reads this, never the strap lease.
  final Rx<SyncRunSnapshot> run = Rx(const SyncRunSnapshot());

  /// The last sync of each kind. Each finished kind is kept in
  /// [SyncKindsStorage] and read back by [restorePending] after a restart.
  final Rx<SyncKindsSnapshot> kinds = Rx(SyncKindsSnapshot.initial());

  final Rxn<String> lastError = Rxn<String>();

  set _state(String? next) => lastError.value = next;

  /// True while fetched bytes wait for a manual upload retry. After a restart
  /// it turns true once [restorePending] has read the saved upload.
  bool get hasPendingUpload => _pending != null;

  /// True while a blocked upload's bytes are kept on the phone.
  bool get hasBlockedUpload => _blocked.isNotEmpty;

  /// True while the pending upload waits because of the upload choices, not
  /// because anything failed.
  bool get uploadHeld => uploadHold != null;

  /// Which upload choice the pending upload waits for; null when none.
  UploadHold? get uploadHold => _held == null ? null : _hold;

  /// Loads what was saved before the app last stopped, once: the last sync of
  /// each kind, then the pending upload. The saved bytes and session id are
  /// kept exactly; they are dropped when the server is not the one they were
  /// prepared for, or when they cannot be read back whole.
  /// A storage that cannot be read leaves no pending upload and is logged;
  /// the strap is fetched again from the server's marks.
  Future<void> restorePending() => _restoring ??= _restoreSaved();

  Future<void> _restoreSaved() async {
    await _restoreKinds();
    await _restore();
  }

  Future<void> _restoreKinds() async {
    final storage = _kindsStorage;
    if (storage == null) return;
    try {
      final saved = await storage.load();
      if (saved != null && !kinds.value.hasRun) kinds.value = saved;
    } catch (e) {
      syncLog('• last sync per kind not restored', error: e);
    }
  }

  /// Shows [next] and keeps it, in order with every other saved write. A
  /// failed write is logged; the page still shows [next] for this run.
  Future<void> _keepKinds(SyncKindsSnapshot next) async {
    kinds.value = next;
    final storage = _kindsStorage;
    if (storage == null) return;
    try {
      await _storeOp(() => storage.save(next));
    } catch (e) {
      syncLog('• last sync per kind not saved', error: e);
    }
  }

  /// Completes once every write to the saved upload issued so far is done.
  @visibleForTesting
  Future<void> get settled => _storeChain;

  Future<void> _restore() async {
    try {
      final parts = await _store.load();
      if (parts.isEmpty || _pending != null || _blocked.isNotEmpty) return;
      final current = _repository().destination;
      if (parts.any((p) => p.destination != current)) {
        syncLog('• saved upload dropped: it belongs to another server');
        await _forget();
        return;
      }
      final live = [
        for (final part in parts)
          if (!part.isBlocked) part,
      ];
      _blocked.addAll(parts.where((p) => p.isBlocked));
      if (live.isEmpty) {
        _publishPending();
        syncLog('• restored ${_blocked.length} blocked upload(s)');
        return;
      }
      _pending = live.first;
      _queue
        ..clear()
        ..addAll(live.skip(1));
      _publishPending();
      _restoreRetry(live.first.sessionId);
      _armRetryTimer();
      syncLog('• restored saved upload');
    } catch (e) {
      syncLog('• saved upload not restored', error: e);
    }
  }

  /// Runs [op] on [_store] after every earlier write. The returned future
  /// carries the error of [op]; the chain itself does not.
  Future<void> _storeOp(Future<void> Function() op) {
    final next = _storeChain.then((_) => op());
    _storeChain = next.then((_) {}, onError: (Object _) {});
    return next;
  }

  /// Removes everything saved, blocked uploads included. A failure is logged:
  /// the worst case is that a restart resends bytes the server already has,
  /// and it answers with the recorded result.
  Future<void> _forget() async {
    _blocked.clear();
    try {
      await _storeOp(_store.clear);
    } catch (e) {
      syncLog('• saved upload not removed', error: e);
    }
  }

  /// Saves what is still held after a part was confirmed, dropped or
  /// blocked: the live parts, then the blocked ones, which are never
  /// removed here. With nothing held the saved upload is removed.
  Future<void> _persistParts() async {
    final held = _held;
    final parts = [if (held != null) held, ..._queue, ..._blocked];
    try {
      await _storeOp(() => parts.isEmpty ? _store.clear() : _store.save(parts));
    } catch (e) {
      syncLog('• saved upload not updated', error: e);
    }
  }

  /// Takes back the wait saved for [sessionId] after a restart. A wait saved
  /// for another session is removed.
  void _restoreRetry(String sessionId) {
    final saved = _retryStorage?.load();
    if (saved == null) return;
    if (saved.sessionId != sessionId) {
      unawaited(_clearRetry());
      return;
    }
    _uploadAttempts = saved.attempts;
    nextUploadTryAt.value = saved.nextTryAt;
  }

  /// No wait for the next send: the upload went through, or a new one begins.
  Future<void> _clearRetry() async {
    _cancelRetryTimer();
    _uploadAttempts = 0;
    nextUploadTryAt.value = null;
    try {
      await _retryStorage?.clear();
    } catch (e) {
      syncLog('• upload retry time not removed', error: e);
    }
  }

  /// Sets and keeps the earliest automatic resend of [pending] after a
  /// failed send: the server's `Retry-After` for 429 and 503 when it sent a
  /// readable one, otherwise capped exponential backoff with jitter. A
  /// `Retry-After` of zero names no time, so it counts as unreadable: the
  /// resend must not loop.
  ///
  /// The strap read is over and its bytes are saved, so setup ends here: left
  /// pending, it would hold back the resend of the first upload.
  Future<void> _scheduleRetry(PendingUpload pending, Object? error) async {
    await _auth.completeSetup();
    final asked = switch (error) {
      ApiException(
        type: ApiFailureType.rateLimited || ApiFailureType.serverBusy,
        :final retryAfter,
      ) =>
        parseRetryAfter(retryAfter, _now()),
      _ => null,
    };
    final Duration wait;
    if (asked != null && asked > Duration.zero) {
      wait = asked;
    } else {
      _uploadAttempts++;
      wait = uploadBackoff(_uploadAttempts, _random);
    }
    final next = _now().add(wait);
    nextUploadTryAt.value = next;
    _armRetryTimer();
    syncLog('• next automatic upload try in ${wait.inSeconds} s');
    try {
      await _retryStorage?.save(
        UploadRetryState(
          sessionId: pending.sessionId,
          attempts: _uploadAttempts,
          nextTryAt: next,
        ),
      );
    } catch (e) {
      syncLog('• upload retry time not saved', error: e);
    }
  }

  /// True while an automatic send must wait for the saved retry time.
  bool get _retryWaiting {
    final next = nextUploadTryAt.value;
    return next != null && _now().isBefore(next);
  }

  /// Replaces the wake-up with one that fires at [nextUploadTryAt]. Nothing
  /// is armed without a held upload, without a wait, or for a time already
  /// reached: an overdue upload is the start-up resend's or the connection
  /// wake-up's to send, never a zero-delay loop.
  void _armRetryTimer() {
    _cancelRetryTimer();
    final next = nextUploadTryAt.value;
    if (_closed || _held == null || next == null) return;
    final wait = next.difference(_now());
    if (wait <= Duration.zero) return;
    _retryTimer = Timer(wait, () {
      _retryTimer = null;
      _wake();
    });
  }

  void _cancelRetryTimer() {
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  void _onConnectionChanged(UploadConnection? connection) {
    if (connection == null || _held == null) return;
    // Only a failed send and a Wi-Fi hold wait for the connection.
    if (nextUploadTryAt.value == null && _hold != UploadHold.waitingForWifi) {
      return;
    }
    _wake();
  }

  void _wake() => unawaited(
    _autoResend(wakeup: true).catchError(
      (Object e) => syncLog('• automatic upload wake-up failed', error: e),
    ),
  );

  /// The pending upload may be resent automatically by [_autoResend].
  bool _canAutoResend({required bool wakeup}) =>
      !_closed &&
      !_running &&
      _held != null &&
      (!wakeup ||
          nextUploadTryAt.value != null ||
          _hold == UploadHold.waitingForWifi);

  /// A paired strap, with its key, and no first-time setup under way.
  Future<bool> _autoEligible() async =>
      await _auth.hasKey() &&
      await _auth.hasMac() &&
      !await _auth.isSetupPending();

  /// Resends the saved upload as it is, with no strap, when every gate
  /// agrees: auth, the saved retry time, the upload choices and the phone's
  /// connection. Every gate is read again after the reads that awaited, so a
  /// manual send, a clear or a close in between is never overtaken. A hold
  /// arms nothing: the next start-up or connection change tries again.
  /// [wakeup] is a timer or connection wake-up, which needs a saved wait or
  /// an upload held for Wi-Fi.
  Future<void> _autoResend({bool wakeup = false}) async {
    if (_autoResending) return;
    _autoResending = true;
    try {
      if (!await _autoEligible() || !_canAutoResend(wakeup: wakeup)) return;
      if (_retryWaiting) {
        syncLog(
          'Auto-sync skipped: the saved upload waits until '
          '${nextUploadTryAt.value!.toIso8601String()}',
        );
        _armRetryTimer();
        return;
      }
      final hold = await _automaticHold();
      if (hold != null) {
        _hold = hold;
        syncLog('Auto-sync skipped: the saved upload waits (upload choices)');
        return;
      }
      if (await _phoneOffline()) {
        syncLog('Auto-sync skipped: the phone is offline; the upload waits');
        return;
      }
      if (!_canAutoResend(wakeup: wakeup)) return;
      if (_retryWaiting) {
        _armRetryTimer();
        return;
      }
      syncLog('Auto-sync: resending the saved upload');
      await _resendSaved();
    } finally {
      _autoResending = false;
    }
  }

  @override
  void onClose() {
    _closed = true;
    _cancelRetryTimer();
    cancelManualResume();
    _connectionWorker?.dispose();
    super.onClose();
  }

  Future<SyncRunOutcome> connect() => _sync();

  /// The one manual sync policy behind pull-to-refresh, Sync now, Retry and
  /// the other manual entries. A request within 120 seconds of a success still
  /// checks the delta: there is no "already synced" short-circuit.
  ///
  /// A request made while a run is in flight joins it first and then checks
  /// the delta, so a tap, an auto-sync and a reconnect never read at once.
  /// Bluetooth off arms the run for one ready signal and is explained; a
  /// dismissal cancels it. A missing permission is explained and stays
  /// retryable.
  Future<SyncRunOutcome> manualSync() {
    _band.endOwnerHold();
    return _requestSync();
  }

  Future<SyncRunOutcome> _requestSync() => _manualRequest ??= _manualOnce()
      .whenComplete(() => _manualRequest = null);

  Future<SyncRunOutcome> _manualOnce() async {
    await restorePending();
    while (true) {
      final active = _activeRun;
      if (active != null) {
        await active.future;
        continue;
      }
      final radio = await _radioState();
      // The radio read awaited: a run may have started in that gap, and a
      // refusal would open a trace over its own.
      if (_activeRun != null) continue;
      if (radio == BandRadioState.off) {
        _armRadioResume();
        return _radioRefused(
          BandFailure.bluetoothOff,
          SyncTraceReason.radioOff,
        );
      }
      if (radio == BandRadioState.permissionMissing) {
        return _radioRefused(
          BandFailure.permissionMissing,
          SyncTraceReason.permissionMissing,
        );
      }
      // No await between the last check and the run taking the guard.
      return _sync();
    }
  }

  /// Asks the phone to turn Bluetooth on and syncs once it is on. The ready
  /// signal armed here is the one resume that runs the request, so this never
  /// starts a second run beside it. While the radio is still off the request
  /// stays armed and the answer says so; once it is on the request joins the
  /// resumed run or runs it, and the answer is that run's outcome.
  Future<SyncRunOutcome> turnBluetoothOnAndSync() async {
    _armRadioResume();
    try {
      await _band.turnBluetoothOn();
    } catch (e) {
      // The request stays armed; the next manual entry re-reads the radio.
      syncLog('• Bluetooth turn on failed', error: e);
      return _bluetoothStillOff();
    }
    if (await _radioState() == BandRadioState.off) return _bluetoothStillOff();
    cancelManualResume();
    return manualSync();
  }

  SyncRunOutcome _bluetoothStillOff() => SyncFailed(
    bandFailureMessage(BandFailure.bluetoothOff),
    cause: SyncFailureCause.bluetoothOff,
  );

  /// Stops a requested run from starting when Bluetooth turns on. The page's
  /// dismiss action uses it; a later manual request may arm it again.
  void cancelManualResume() {
    final wait = _radioResume;
    _radioResume = null;
    unawaited(wait?.cancel());
  }

  Future<BandRadioState?> _radioState() async {
    try {
      return await _band.bluetoothState();
    } catch (e) {
      syncLog('• Bluetooth state not read; the strap report decides', error: e);
      return null;
    }
  }

  /// Explains why no strap was read, in the trace and [lastError], without
  /// publishing a run: a radio check is not a failed sync.
  SyncRunOutcome _radioRefused(BandFailure failure, String reason) {
    final outcome = SyncFailed(
      bandFailureMessage(failure),
      cause: failure == BandFailure.bluetoothOff
          ? SyncFailureCause.bluetoothOff
          : SyncFailureCause.permissionMissing,
    );
    syncLog('✗ ${outcome.message}');
    _state = outcome.message;
    _beginTrace('manual', phase: 'connecting');
    _traceReasonHint = reason;
    _traceEnd(outcome);
    return outcome;
  }

  /// Waits for Bluetooth to come back on, then runs the request once.
  void _armRadioResume() {
    if (_closed || _radioResume != null) return;
    _radioResume = _band.bluetoothChanges.listen(
      (state) {
        if (state != BandRadioState.ready) return;
        cancelManualResume();
        if (_closed) return;
        unawaited(
          _requestSync().catchError((Object e) {
            syncLog('• Bluetooth resume failed', error: e);
            return const SyncFailed(
              'Sync failed after Bluetooth turned on. Try again.',
            );
          }),
        );
      },
      onError: (Object e) {
        syncLog('• Bluetooth wait failed', error: e);
        cancelManualResume();
      },
    );
  }

  void _beginActiveRun() => _activeRun = Completer<void>();

  void _endActiveRun() {
    final active = _activeRun;
    _activeRun = null;
    if (active != null && !active.isCompleted) active.complete();
  }

  /// Setup step: connects to the freshly paired strap and reads its health
  /// settings, so a bad pairing fails before the first sync.
  /// Returns false after recording the failure in [lastError].
  Future<bool> connectForSetup() {
    _band.endOwnerHold();
    syncLog('Connecting for initial setup');
    return _guarded(
      () => _band.withLink(BandSessionOp.strapConfig, (link) async {
        await _reconcileHealthConfig(link);
        return true;
      }),
      disconnectedMessage: 'Strap disconnected during setup.',
    );
  }

  /// Final setup step: the first sync, which fetches everything the strap
  /// holds.
  Future<SyncRunOutcome> startSetupSync() async {
    _band.endOwnerHold();
    await _auth.markSetupPending();
    return _sync(trigger: 'setup');
  }

  /// Syncs on app start when a strap is paired and nothing synced recently.
  /// Skips silently, never as an error, whenever another operation holds the
  /// strap.
  ///
  /// A waiting upload (for example one restored after a restart) is resent
  /// as it is saved: same bytes and session id, and no strap. The resend does
  /// not wait for the cooldown: the cooldown guards
  /// reading the strap, and a resend reads nothing. Only the saved retry time
  /// and the upload choices (such as Wi-Fi only) hold it back. A saved retry
  /// time that is still ahead arms one wake-up that resends then, through the
  /// same checks and never reading the strap. The strap is
  /// read only by a later auto-sync, once that upload is confirmed or
  /// dropped, and only when the last fetch is older than the cooldown.
  Future<void> scheduleAutoConnect() => _autoConnecting ??= _autoConnect()
      .whenComplete(() => _autoConnecting = null);

  Future<void> _autoConnect() async {
    await restorePending();
    if (_closed || _running) return;
    if (_pending != null) {
      await _autoResend();
      return;
    }
    if (!await _autoEligible() || _closed || _running || _pending != null) {
      return;
    }
    if (_strapBusy || _automaticBlocked) return;
    if (await _fetchedRecently()) {
      syncLog(
        'Auto-sync skipped: last fetch is within '
        '${autoSyncCooldown.inMinutes} minutes',
      );
      return;
    }
    // Let flutter_blue_plus finish post-hot-restart cleanup before connecting.
    await _delay(const Duration(milliseconds: 800));
    if (await _auth.isSetupPending() ||
        _running ||
        _pending != null ||
        _strapBusy ||
        _automaticBlocked) {
      return;
    }
    syncLog('Auto-sync: connecting to saved strap');
    await _sync(automatic: true);
  }

  /// The auto-sync resend: [_uploadAll] with no strap. The fetch time is saved
  /// after the attempt, so the strap is not read right after a resend; a
  /// failed resend waits for the saved retry time.
  Future<void> _resendSaved() async {
    if (_running || _pending == null) return;
    _running = true;
    _beginActiveRun();
    _beginTrace('resend', phase: 'uploading');
    try {
      _finish(await _uploadAll());
    } catch (e) {
      syncLog('✗ unexpected resend failure', error: e);
      _traceReasonHint = SyncTraceReason.unexpected;
      _finish(
        SyncFailed(
          'Sync failed: ${friendlyError(e).message}',
          hasPendingUpload: _pending != null,
          canRetryUpload: _pending != null,
        ),
      );
    } finally {
      await _saveFetchTime();
      _running = false;
      _endActiveRun();
    }
  }

  /// Sends the held upload again, with no strap and no new fetch. While
  /// Wi-Fi only is on and the phone is on mobile data it sends nothing, unless
  /// [useMobileDataOnce] lifts that for this send.
  Future<SyncRunOutcome> retryLastUpload({
    bool useMobileDataOnce = false,
  }) async {
    await restorePending();
    if (_running) return _refuse(_busyMessage);
    if (_pending == null) {
      return const SyncFailed('No upload is waiting. Sync first.');
    }
    if (!useMobileDataOnce && await _wifiOnlyHolds()) {
      return _refuseHeld(UploadHold.waitingForWifi);
    }
    // The connection read awaited; an automatic resend may have run since.
    if (_running) return _refuse(_busyMessage);
    if (_pending == null) {
      return const SyncFailed('No upload is waiting. Sync first.');
    }
    _running = true;
    _beginActiveRun();
    _beginTrace('retry_upload', phase: 'uploading');
    try {
      final outcome = await _uploadAll();
      return _finish(outcome);
    } catch (e) {
      syncLog('✗ unexpected retry failure', error: e);
      _traceReasonHint = SyncTraceReason.unexpected;
      return _finish(
        SyncFailed(
          'Sync failed: ${friendlyError(e).message}',
          hasPendingUpload: _pending != null,
          canRetryUpload: _pending != null,
        ),
      );
    } finally {
      _running = false;
      _endActiveRun();
    }
  }

  /// A rejected key or the owner's disconnect.
  bool get _automaticBlocked =>
      _band.automaticConnectBlocked || _band.disconnectedByOwner;

  /// True when an automatic run would be refused: live HR is running, or some
  /// operation holds the strap other than band alerts that can pause now.
  bool get _strapBusy =>
      _band.snapshot.value.liveHr ||
      switch (_band.snapshot.value.activeOp) {
        BandSessionOp.none => false,
        BandSessionOp.bandAlerts => !(_alerts?.canYieldNow ?? false),
        _ => true,
      };

  /// Runs the strap part of a sync with band alerts paused, when they are on.
  Future<T> _withAlertsPaused<T>(Future<T> Function() op) =>
      _alerts?.yieldFor(op) ?? op();

  /// Why an automatic upload must wait now; null when it may go.
  Future<UploadHold?> _automaticHold() async {
    try {
      return await _uploadGate?.automaticHold();
    } catch (e) {
      syncLog('• connection not read; the upload is not held', error: e);
      return null;
    }
  }

  /// True when the phone reports no network connection at all.
  Future<bool> _phoneOffline() async {
    try {
      return await _uploadGate?.isOffline() ?? false;
    } catch (e) {
      syncLog('• connection not read', error: e);
      return false;
    }
  }

  Future<bool> _wifiOnlyHolds() async {
    try {
      return await _uploadGate?.wifiOnlyHolds() ?? false;
    } catch (e) {
      syncLog('• connection not read; the upload is not held', error: e);
      return false;
    }
  }

  /// The fetched bytes stay saved on the phone for a manual upload.
  SyncFailed _holdFailure(
    UploadHold hold,
    Map<String, TypeFetchOutcome> missing,
  ) => SyncFailed(
    switch (hold) {
      UploadHold.waitingForWifi => _waitingForWifiMessage,
      UploadHold.afterSyncOff => _afterSyncOffMessage,
    },
    held: true,
    hasPendingUpload: true,
    canRetryUpload: true,
    recovery: SyncRecovery.retryUpload,
    missingTypes: missing,
  );

  /// Records a held send without touching the active run's snapshot.
  SyncRunOutcome _refuseHeld(UploadHold hold) {
    _hold = hold;
    final outcome = _holdFailure(hold, const {});
    syncLog('✗ ${outcome.message}');
    _state = outcome.message;
    return outcome;
  }

  Future<SyncRunOutcome> _sync({
    bool automatic = false,
    String? trigger,
  }) async {
    if (_running) return _refuse(_busyMessage);
    _running = true;
    _beginActiveRun();
    _beginTrace(
      trigger ?? (automatic ? 'automatic' : 'manual'),
      phase: 'connecting',
    );
    _enter(SyncPhase.connecting);
    kinds.value = kinds.value.begin();
    try {
      await restorePending();
      final waiting = _pending;
      if (waiting != null) {
        final retried = await _uploadAll();
        if (retried is! SyncAccepted) return _finish(retried);
        _enter(SyncPhase.connecting);
      }
      final plan = await _planWindow();
      _enter(SyncPhase.fetching);
      final SyncPayload payload;
      try {
        // A health read right after a reconnect is short, and the sync
        // reconciles the health settings itself.
        payload = await _withAlertsPaused(() async {
          await _band.waitWhileHeldBy(BandSessionOp.strapConfig);
          return _band.withLink(BandSessionOp.sync, (link) async {
            _trace?.lease('sync');
            // Every accepted page is confirmed transfer for the kind being read,
            // so the pages move while a long read runs. The fetch may leave
            // through an exception; the callback must not outlive this run.
            link.onPageAccepted = _recordPage;
            try {
              final strapConfig = await _reconcileHealthConfig(link);
              final endpointList = await link.readEndpointList();
              syncLog(
                endpointList == null
                    ? '• endpoint list unavailable; every endpoint is asked'
                    : '✓ endpoint list: ${endpointList.entries.length} endpoints',
              );
              final session = await fetchSession(
                client: link,
                deviceMac: await _auth.readMac(),
                plan: plan,
                strapConfig: strapConfig,
                onProgress: (finished, total, {double typeFraction = 0}) {
                  final fetched = total == 0
                      ? 80
                      : ((finished + typeFraction) * 80 / total).round();
                  // A pushed type raises the total mid-fetch; the bar never
                  // steps back for it.
                  _setProgress(math.max(run.value.progressPct, fetched));
                },
                onType: (key) {
                  final next = kinds.value.reached(key);
                  kinds.value = next;
                  _publishKind(next);
                },
                trace: _trace,
              );
              await link.writeClock();
              // The clock replies of this write belong to this upload too.
              return _withoutKnownReadiness(
                session.withProbe(link.probeEntries),
              );
            } finally {
              link.onPageAccepted = null;
            }
          });
        });
        _trace?.lease(_leaseToken);
      } on BandUnavailable catch (e) {
        _traceReasonHint = syncTraceReasonForBand(e.failure);
        await _keepKinds(kinds.value.interrupted(_disconnected, _now()));
        return _finish(
          SyncFailed(
            e.message,
            heldBy: e.heldBy,
            cause: switch (e.failure) {
              // No failure means another strap operation holds the lease.
              null || BandFailure.workoutRunning => SyncFailureCause.bandBusy,
              BandFailure.interrupted => SyncFailureCause.cancelled,
              BandFailure.linkLost => SyncFailureCause.linkDropped,
              BandFailure.bluetoothOff => SyncFailureCause.bluetoothOff,
              BandFailure.permissionMissing =>
                SyncFailureCause.permissionMissing,
              _ => SyncFailureCause.other,
            },
          ),
        );
      } on HealthConfigError catch (e) {
        await _keepKinds(kinds.value.interrupted(_disconnected, _now()));
        return _finish(
          SyncFailed(e.message, cause: SyncFailureCause.strapSettings),
        );
      } on BandLinkDisconnectedException {
        await _keepKinds(kinds.value.interrupted(_disconnected, _now()));
        return _finish(
          const SyncFailed(
            _disconnectedMessage,
            cause: SyncFailureCause.linkDropped,
          ),
        );
      } catch (e) {
        syncLog('✗ unexpected failure', error: e);
        _traceReasonHint = SyncTraceReason.unexpected;
        await _keepKinds(
          kinds.value.interrupted(TypeFetchOutcome.failed, _now()),
        );
        return _finish(SyncFailed('Sync failed: ${friendlyError(e).message}'));
      }
      await _keepKinds(kinds.value.fetched(payload, _now()));
      final battery = payload.session.batteryPercent;
      if (battery != null) {
        // The level is a cache for the page; a storage failure must not
        // strand the bytes the run already fetched.
        try {
          await _auth.saveBattery(battery);
        } catch (e) {
          syncLog('• battery not saved', error: e);
        }
      }
      syncLog('✓ fetch done, strap stays connected');
      final missing = _measuredMissing(payload);
      SyncRunOutcome outcome;
      if (payload.rawByCode.isEmpty) {
        // A type the fetch did not complete is not proof of an empty delta.
        // Reporting one as nothing new hid a refused or failed read.
        final unread = payload.incompleteTypes;
        if (missing.isNotEmpty || unread.isNotEmpty) {
          _traceReasonHint = SyncTraceReason.noData;
          outcome = SyncFailed(
            _noDataMessage,
            missingTypes: Map.unmodifiable({...missing, ...unread}),
          );
        } else {
          outcome = const SyncNothingNew();
        }
      } else {
        outcome = await _prepareAndUpload(
          payload,
          missing,
          automatic: automatic,
        );
      }
      await _saveFetchTime();
      return _finish(outcome);
    } on CoverageUnavailableException {
      await _keepKinds(
        kinds.value.interrupted(TypeFetchOutcome.failed, _now()),
      );
      return _finish(const SyncFailed(_coverageUnavailableMessage));
    } catch (e) {
      syncLog('✗ unexpected failure', error: e);
      _traceReasonHint = SyncTraceReason.unexpected;
      return _finish(SyncFailed('Sync failed: ${friendlyError(e).message}'));
    } finally {
      _running = false;
      _endActiveRun();
    }
  }

  /// Runs the strap operation and turns every way it can fail into
  /// [lastError].
  Future<bool> _guarded(
    Future<bool> Function() body, {
    required String disconnectedMessage,
  }) async {
    _state = null;
    try {
      return await body();
    } on BandUnavailable catch (e) {
      return _fail(e.message);
    } on HealthConfigError catch (e) {
      return _fail(e.message);
    } on BandLinkDisconnectedException {
      return _fail(disconnectedMessage);
    } catch (e) {
      syncLog('✗ unexpected failure', error: e);
      return _fail('Sync failed: ${friendlyError(e).message}');
    }
  }

  /// Reads the strap's health settings, applying the user's saved choices. A
  /// mismatch on a live link is logged and the run continues with the values
  /// the strap actually reports; a lost link throws [HealthConfigError].
  Future<HealthConfigSnapshot?> _reconcileHealthConfig(BandLink link) async {
    try {
      final config = await _reconcileWithinSession(link);
      syncLog('✓ health configuration read');
      return config;
    } on HealthConfigError catch (error) {
      if (error.requiresReconnect || !link.isCommsReady) rethrow;
      syncLog('• health configuration mismatch: ${error.message}');
      return error.actual;
    }
  }

  /// A coverage response the app cannot read stops the run: a guessed window
  /// could re-read history or skip data the server already holds.
  Future<SyncWindowPlan> _planWindow() async {
    final SyncCoverage coverage;
    try {
      coverage = await _fetchCoverage();
    } catch (e) {
      syncLog('✗ coverage fetch failed', error: e);
      _traceReasonHint = SyncTraceReason.coverageUnavailable;
      throw const CoverageUnavailableException();
    }
    try {
      await _clocks?.forgetReadinessConfirmed(
        readinessParts.where((part) => !coverage.cursors.containsKey(part)),
      );
    } catch (e) {
      syncLog('• confirmed readiness replies not cleared', error: e);
    }
    final plan = SyncWindow.plan(
      coverage: coverage,
      now: _now(),
      // Without a store there is nowhere to remember the relink, so it never
      // runs.
      relinkWorkouts: !(_clocks?.workoutRelinkDone ?? true),
    );
    plan.logLines.forEach(syncLog);
    final through = plan.backendDataThrough;
    if (through != null) {
      final gap = _now().difference(through);
      syncLog('Gap to fill: ${gap.inHours}h ${gap.inMinutes.remainder(60)}m');
    }
    return plan;
  }

  /// The strap answers its readiness jobs on every request, so a reply the
  /// server already confirmed adds no part, and one without records (no
  /// cursor) only travels with other data.
  SyncPayload _withoutKnownReadiness(SyncPayload payload) {
    final replies = [
      for (final entry in payload.catalog.chunked)
        if (readinessParts.contains(entry.code) &&
            payload.rawByCode.containsKey(entry.code))
          entry,
    ];
    if (replies.isEmpty) return payload;
    final confirmed =
        _clocks?.readinessConfirmed(
          _readinessScope(
            _repository().destination,
            payload.session.deviceMac,
          ),
        ) ??
        const {};
    final drop = <String>{};
    final recordless = <String>{};
    var hasNewScore = false;
    for (final entry in replies) {
      if (entry.cursor == null) {
        recordless.add(entry.code);
      } else if (confirmed[entry.code] ==
          _digest(payload.rawByCode[entry.code]!)) {
        drop.add(entry.code);
      } else {
        hasNewScore = true;
      }
    }
    if (!hasNewScore &&
        payload.rawByCode.keys.every(readinessParts.contains)) {
      drop.addAll(recordless);
    }
    if (drop.isEmpty) return payload;
    return SyncPayload(
      session: payload.session,
      catalog: SessionCatalog(
        chunked: List.unmodifiable([
          for (final entry in payload.catalog.chunked)
            if (!drop.contains(entry.code)) entry,
        ]),
        strapConfig: payload.catalog.strapConfig,
      ),
      rawByCode: Map.unmodifiable({
        for (final entry in payload.rawByCode.entries)
          if (!drop.contains(entry.key)) entry.key: entry.value,
      }),
      incompleteTypes: payload.incompleteTypes,
      probe: payload.probe,
    );
  }

  static String _readinessScope(String destination, String? mac) =>
      '$destination $mac';

  static String _digest(Uint8List bytes) => sha256.convert(bytes).toString();

  Future<void> _confirmReadiness(
    PendingUpload pending,
    IngestResult result,
  ) async {
    final stored = {
      for (final entry in pending.readinessDigests.entries)
        if (!result.rejectedCodes.contains(entry.key)) entry.key: entry.value,
    };
    if (stored.isEmpty) return;
    try {
      await _clocks?.saveReadinessConfirmed(
        _readinessScope(pending.destination, pending.deviceMac),
        stored,
      );
    } catch (e) {
      syncLog('• confirmed readiness replies not saved', error: e);
    }
  }

  /// Freezes the fetched bytes, saves them on the phone, and only then sends.
  /// Bytes that could not be saved are never sent: a restart could not resend
  /// them exactly. The strap still holds the data and the server's marks have
  /// not moved, so the next sync fetches it again.
  Future<SyncRunOutcome> _prepareAndUpload(
    SyncPayload payload,
    Map<String, TypeFetchOutcome> missing, {
    required bool automatic,
  }) async {
    final List<PendingUpload> parts;
    try {
      parts = await _prepare(payload, missing);
    } on IngestEncodingException catch (e) {
      _traceReasonHint = SyncTraceReason.encoding;
      return SyncFailed(e.message, missingTypes: missing);
    } catch (e) {
      syncLog('✗ upload preparation failed', error: e);
      _traceReasonHint = SyncTraceReason.unexpected;
      return SyncFailed(
        'Sync failed: ${friendlyError(e).message}',
        missingTypes: missing,
      );
    }
    try {
      await _storeOp(() => _store.save([...parts, ..._blocked]));
    } catch (e) {
      syncLog('✗ upload could not be saved', error: e);
      _traceReasonHint = SyncTraceReason.localSave;
      return SyncFailed(_notSavedMessage, missingTypes: missing);
    }
    _pending = parts.first;
    _queue
      ..clear()
      ..addAll(parts.skip(1));
    _publishPending();
    // A new session never inherits the wait of an older one.
    await _clearRetry();
    // An automatic sync keeps what it fetched, saved, when the upload choices
    // say it must wait; the owner sends it with Upload now.
    final hold = automatic ? await _automaticHold() : null;
    if (hold != null) {
      _hold = hold;
      return _holdFailure(hold, missing);
    }
    try {
      return await _uploadAll();
    } catch (e) {
      syncLog('✗ upload failed unexpectedly', error: e);
      _traceReasonHint = SyncTraceReason.unexpected;
      return SyncFailed(
        'Sync failed: ${friendlyError(e).message}',
        missingTypes: missing,
      );
    }
  }

  Future<List<PendingUpload>> _prepare(
    SyncPayload payload,
    Map<String, TypeFetchOutcome> missing,
  ) async {
    final destination = _repository().destination;
    final parts = splitForUpload(payload, budgetBytes: _encoder.uploadBudget);
    final uploads = <PendingUpload>[];
    for (final part in parts) {
      final encoded = await _encoder.encode(part);
      uploads.add(
        PendingUpload(
          pairMarked: part.catalog.chunked.any(
            (e) => workoutPairCodes.contains(e.code) && e.cursor != null,
          ),
          sessionId: encoded.sessionId,
          body: encoded.body,
          contentType: encoded.contentType,
          destination: destination,
          deviceMac: part.session.deviceMac,
          missingTypes: missing,
          savedAt: _now(),
          readinessDigests: {
            for (final entry in part.catalog.chunked)
              if (encoded.jobParts.contains(entry.code) &&
                  readinessParts.contains(entry.code) &&
                  entry.cursor != null)
                entry.code: _digest(part.rawByCode[entry.code]!),
          },
        ),
      );
    }
    return List.unmodifiable(uploads);
  }

  /// Sends the pending part and every queued part after it, in order. A
  /// refused part stops the run with that part still pending.
  Future<SyncRunOutcome> _uploadAll() async {
    var partial = false;
    final partialCodes = <String>{};
    final rejectedCodes = <String>{};
    var storedRows = 0;
    final totalParts = 1 + _queue.length;
    var acceptedParts = 0;
    _hold = null;
    _sendSentBytes = 0;
    _sendTotalBytes = pendingSummary.value.bytes;
    _relink = _RelinkTally();
    _publishPending();
    _enter(SyncPhase.uploading);
    while (true) {
      final sending = _pending!;
      final outcome = await _upload(sending, part: acceptedParts + 1);
      if (outcome is! SyncAccepted) return outcome;
      _sendSentBytes += sending.body.length;
      partial = partial || outcome.partial;
      partialCodes.addAll(outcome.partialCodes);
      rejectedCodes.addAll(outcome.rejectedCodes);
      storedRows += outcome.storedRows;
      acceptedParts++;
      // Only a confirmed server result moves the bar.
      _setProgress(80 + (acceptedParts * 20 / totalParts).round());
      if (_queue.isEmpty) {
        await _finishRelink();
        return SyncAccepted(
          partial: partial,
          partialCodes: List.unmodifiable(partialCodes),
          rejectedCodes: List.unmodifiable(rejectedCodes),
          storedRows: storedRows,
          refreshFailed: outcome.refreshFailed,
          missingTypes: outcome.missingTypes,
        );
      }
      _pending = _queue.removeAt(0);
      await _persistParts();
    }
  }

  /// What the accepted parts of the current send say about the one-off
  /// workout relink.
  _RelinkTally _relink = _RelinkTally();

  /// Marks the relink done once the whole send carried the marked workout
  /// pair and the server accepted it whole. Anything less leaves it unset;
  /// the next sync reads the pair again, which the server takes idempotently.
  /// An `unmatched_workout_detail` warning does not hold it back: the server
  /// drops zero-length summaries, so their detail pages stay unmatched on
  /// every re-read.
  Future<void> _finishRelink() async {
    final tally = _relink;
    if (!tally.done) return;
    try {
      await _clocks?.saveWorkoutRelinkDone(_now());
    } catch (e) {
      syncLog('• workout relink flag not saved', error: e);
    }
  }

  /// Sends [pending] once. The strap is not used and the pending bytes are
  /// never rewritten.
  Future<SyncRunOutcome> _upload(
    PendingUpload pending, {
    required int part,
  }) async {
    _enter(SyncPhase.uploading);
    final startedAt = _now();
    final bytes = pending.body.length;
    final repository = _repository();
    // The account guard: bytes prepared for another server are never
    // sent to this one. They stay saved, blocked.
    if (pending.destination != repository.destination) {
      _traceReasonHint = SyncTraceReason.destinationChanged;
      _trace?.receipt(
        part: part,
        bytes: bytes,
        elapsed: _now().difference(startedAt),
        receipt: 'blocked',
        reason: SyncTraceReason.destinationChanged,
      );
      return _blockDestination(pending);
    }
    final attempt = await SyncCommitter(repository: repository).commit(pending);
    switch (attempt) {
      case UploadAccepted(:final result):
        if (result.sessionId != pending.sessionId) {
          _traceReasonHint = SyncTraceReason.sessionMismatch;
          _trace?.receipt(
            part: part,
            bytes: bytes,
            elapsed: _now().difference(startedAt),
            receipt: 'refused',
            reason: SyncTraceReason.sessionMismatch,
          );
          await _scheduleRetry(pending, null);
          return SyncFailed(
            _otherSessionMessage,
            hasPendingUpload: true,
            canRetryUpload: true,
            recovery: SyncRecovery.retryUpload,
            missingTypes: pending.missingTypes,
          );
        }
        await _keepKinds(kinds.value.uploaded(result, _now()));
        _relink.add(pending, result);
        await _confirmReadiness(pending, result);
        final lastPart = _queue.isEmpty;
        await _clearRetry();
        if (lastPart) {
          _pending = null;
          _queue.clear();
          await _persistParts();
          await _auth.completeSetup();
        }
        final refreshFailed = lastPart ? await _refresh() : false;
        final rejected = result.rejectedCodes.toList()..sort();
        final acceptedPartial =
            !result.complete ||
            rejected.isNotEmpty ||
            pending.missingTypes.isNotEmpty;
        _trace?.receipt(
          part: part,
          bytes: bytes,
          elapsed: _now().difference(startedAt),
          receipt: acceptedPartial ? 'partial' : 'accepted',
          storedRows: result.storedRows,
        );
        return SyncAccepted(
          // A readable partial is committed and is never resent to repair it.
          partial:
              !result.complete ||
              rejected.isNotEmpty ||
              pending.missingTypes.isNotEmpty,
          partialCodes: result.partialCodes,
          rejectedCodes: rejected,
          storedRows: result.storedRows,
          refreshFailed: refreshFailed,
          missingTypes: pending.missingTypes,
        );
      case UploadRequestRejected(:final error):
        // Nothing in the request counts as stored, and the same bytes would
        // be refused again, so the upload is dropped. Its types are fetched
        // again from the server's unmoved marks.
        _traceReasonHint = SyncTraceReason.requestRejected;
        _trace?.receipt(
          part: part,
          bytes: bytes,
          elapsed: _now().difference(startedAt),
          receipt: 'request_rejected',
          reason: SyncTraceReason.requestRejected,
          status: error.statusCode,
        );
        _pending = null;
        _queue.clear();
        await _clearRetry();
        await _persistParts();
        return SyncFailed(
          _requestRejectedMessage,
          failureType: error.type,
          requestRejected: true,
          recovery: SyncRecovery.syncAgain,
          missingTypes: pending.missingTypes,
        );
      case UploadRefused(:final error, :final retryable):
        if (error is ApiException && error.type == ApiFailureType.conflict) {
          _traceReasonHint = SyncTraceReason.conflict;
          final blocked = await _blockConflict(pending, error);
          _trace?.receipt(
            part: part,
            bytes: bytes,
            elapsed: _now().difference(startedAt),
            receipt: 'blocked',
            reason: SyncTraceReason.conflict,
          );
          return blocked;
        }
        final reason = error is TimeoutException
            ? SyncTraceReason.timeout
            : error is ApiException
            ? syncTraceReasonForApi(error.type)
            : SyncTraceReason.network;
        _traceReasonHint = reason;
        _trace?.receipt(
          part: part,
          bytes: bytes,
          elapsed: _now().difference(startedAt),
          receipt: 'refused',
          reason: reason,
        );
        if (!retryable) {
          _pending = null;
          _queue.clear();
          await _clearRetry();
          await _persistParts();
          return SyncFailed(
            _uploadMessage(error),
            failureType: _failureType(error),
            recovery: SyncRecovery.syncAgain,
            missingTypes: pending.missingTypes,
          );
        }
        await _scheduleRetry(pending, error);
        return SyncFailed(
          _uploadMessage(error, offline: await _phoneOffline()),
          hasPendingUpload: true,
          canRetryUpload: true,
          serverNeedsTime: error is ApiException && error.isRequestTimeout,
          failureType: _failureType(error),
          recovery: SyncRecovery.retryUpload,
          missingTypes: pending.missingTypes,
        );
    }
  }

  /// The server holds a different upload under this session id (409). The
  /// bytes are kept, blocked with the server's code, and never sent again; a
  /// later sync fetches again under a new session. The parts queued behind it
  /// stay waiting.
  Future<SyncRunOutcome> _blockConflict(
    PendingUpload pending,
    ApiException error,
  ) async {
    final code = error.code ?? sessionConflictCode;
    syncLog('✗ upload blocked: $code');
    _blocked.add(pending.blocked(code));
    _pending = _queue.isEmpty ? null : _queue.removeAt(0);
    await _clearRetry();
    await _persistParts();
    final more = _pending != null;
    return SyncFailed(
      _uploadMessage(error),
      hasPendingUpload: more,
      canRetryUpload: more,
      failureType: error.type,
      blockedCode: code,
      recovery: more ? SyncRecovery.retryUpload : SyncRecovery.syncAgain,
      missingTypes: pending.missingTypes,
    );
  }

  /// The saved bytes were prepared for another server. Every waiting
  /// part is kept, blocked, and none is sent.
  Future<SyncRunOutcome> _blockDestination(PendingUpload pending) async {
    syncLog('✗ upload blocked: $destinationChangedCode');
    _blocked.add(pending.blocked(destinationChangedCode));
    for (final part in _queue) {
      _blocked.add(part.blocked(destinationChangedCode));
    }
    _queue.clear();
    _pending = null;
    await _clearRetry();
    await _persistParts();
    return SyncFailed(
      _otherAccountMessage,
      blockedCode: destinationChangedCode,
      recovery: SyncRecovery.syncAgain,
      missingTypes: pending.missingTypes,
    );
  }

  ApiFailureType? _failureType(Object error) =>
      error is ApiException ? error.type : null;

  /// Refreshes the cached health data after an accepted upload. A failure
  /// stays a refresh error, never a reason to send the bytes again.
  Future<bool> _refresh() async {
    try {
      await _afterUpload();
      return false;
    } catch (e) {
      syncLog('• health data refresh failed', error: e);
      return true;
    }
  }

  /// Measured types the fetch did not complete. Raw-only types never make a
  /// measured sync partial.
  Map<String, TypeFetchOutcome> _measuredMissing(SyncPayload payload) {
    final measured = {
      for (final type in productionRecordTypes)
        if (type.isMeasured) type.key,
    };
    return Map.unmodifiable({
      for (final entry in payload.incompleteTypes.entries)
        if (measured.contains(entry.key)) entry.key: entry.value,
    });
  }

  String _uploadMessage(Object error, {bool offline = false}) {
    if (error is ApiException && error.isRequestTimeout) {
      return 'The server needs more time for this upload. '
          'The app tries again by itself.';
    }
    final friendly = friendlyApiError(error, offline: offline);
    if (friendly != null) {
      // No network is not a Cloud failure: the upload simply waits.
      if (friendly.message == noInternetMessage) return noInternetMessage;
      return 'Cloud upload failed: ${friendly.message}';
    }
    if (error is TimeoutException) {
      return 'Upload failed: the request timed out. Retry the upload.';
    }
    return 'Upload failed. Retry the upload.';
  }

  /// The cooldown counts the last finished fetch, saved after the upload
  /// attempt. A confirmed ingest time stays with the server's coverage.
  Future<void> _saveFetchTime() async {
    try {
      await _auth.saveLastFetchAt(_now());
    } catch (e) {
      syncLog('• fetch time not saved', error: e);
    }
  }

  /// The cooldown is an automatic fetch throttle, never evidence of ingest.
  Future<bool> _fetchedRecently() async {
    final last = await _auth.readLastFetchAt();
    return last != null && _now().difference(last) < autoSyncCooldown;
  }

  String get _linkToken => _band.snapshot.value.linkState.name;

  String get _leaseToken => syncTraceLeaseFor(_band.snapshot.value.activeOp);

  /// Opens a fixed trace for [trigger]; the fields are bounded tokens only.
  SyncTrace _beginTrace(String trigger, {required String phase}) {
    _traceReasonHint = null;
    final trace = _newTrace(trigger: trigger, link: _linkToken);
    _trace = trace;
    trace.start(phase: phase, lease: _leaseToken);
    return trace;
  }

  void _traceEnd(SyncRunOutcome outcome) {
    final trace = _trace;
    if (trace == null) return;
    final link = _linkToken;
    final lease = _leaseToken;
    switch (outcome) {
      case SyncAccepted(:final partial, :final storedRows, :final missingTypes):
        trace.end(
          'accepted',
          partial: partial,
          storedRows: storedRows,
          missing: missingTypes.keys,
          link: link,
          lease: lease,
        );
      case SyncNothingNew():
        trace.end('nothing_new', link: link, lease: lease);
      case SyncFailed(:final missingTypes):
        trace.end(
          'failed',
          reason: _traceReasonHint ?? _failedReason(outcome),
          missing: missingTypes.keys,
          link: link,
          lease: lease,
        );
    }
    _trace = null;
    _traceReasonHint = null;
  }

  String _failedReason(SyncFailed failed) => failed.held
      ? SyncTraceReason.held
      : syncTraceReasonForCause(failed.cause);

  /// Moves the run to [phase], keeping its start time and, within one phase,
  /// its progress. Fetching starts at 0 and uploading at 80; a new phase
  /// clears the kind and its units, so an upload never shows the last read.
  void _enter(SyncPhase phase) {
    final current = run.value;
    final progress = switch (phase) {
      SyncPhase.fetching =>
        current.phase == SyncPhase.fetching ? current.progressPct : 0,
      SyncPhase.uploading =>
        current.phase == SyncPhase.uploading ? current.progressPct : 80,
      _ => current.progressPct,
    };
    final samePhase = current.phase == phase;
    run.value = SyncRunSnapshot(
      phase: phase,
      progressPct: progress,
      startedAt: current.startedAt ?? _now(),
      kind: samePhase ? current.kind : null,
      kindPosition: samePhase ? current.kindPosition : 0,
      kindTotal: samePhase ? current.kindTotal : 0,
      pages: samePhase ? current.pages : 0,
      bytes: samePhase ? current.bytes : 0,
    );
    _trace?.enterPhase(phase.name, lease: _leaseToken);
  }

  void _setProgress(int pct) {
    final current = run.value;
    run.value = SyncRunSnapshot(
      phase: current.phase,
      progressPct: pct.clamp(0, 100).toInt(),
      startedAt: current.startedAt,
      kind: current.kind,
      kindPosition: current.kindPosition,
      kindTotal: current.kindTotal,
      pages: current.pages,
      bytes: current.bytes,
    );
  }

  /// Publishes the kind the fetch reached: its place in the list, and the
  /// confirmed units for it. A kind change starts the units at zero; the run
  /// clock and the fetch percentage carry over.
  void _publishKind(SyncKindsSnapshot snapshot) {
    final current = run.value;
    final kind = snapshot.current;
    if (kind == null) return;
    final same = current.kind == kind;
    run.value = current.withKind(
      kind: kind,
      kindPosition: snapshot.position,
      kindTotal: snapshot.total,
      pages: same ? current.pages : 0,
      bytes: same ? current.bytes : 0,
    );
  }

  /// One page the strap accepted: the active kind gains a page and its bytes.
  /// A page for a kind the fetch has not announced yet still names that kind.
  void _recordPage(int code, int round, int pageBytes) {
    final current = run.value;
    if (!current.isRunning || current.isUploading) return;
    final kind = syncKindForTypeKey(strapRecordKey(code));
    if (kind == null) return;
    final same = current.kind == kind;
    final snapshot = kinds.value;
    run.value = current.withKind(
      kind: kind,
      kindPosition: same ? current.kindPosition : snapshot.position,
      kindTotal: same ? current.kindTotal : snapshot.total,
      pages: (same ? current.pages : 0) + 1,
      bytes: (same ? current.bytes : 0) + pageBytes,
    );
  }

  SyncRunOutcome _finish(SyncRunOutcome outcome) {
    _traceEnd(outcome);
    if (outcome is SyncFailed) {
      _state = outcome.message;
      syncLog('✗ ${outcome.message}');
    } else {
      _state = null;
      syncLog('✓ ${outcome.message}');
    }
    _recordClocks(outcome);
    run.value = SyncRunSnapshot(outcome: outcome);
    return outcome;
  }

  /// Moves the whole-sync clocks for a run that ended with [outcome]. Only a
  /// run that fetched and uploaded everything moves [lastSyncDone] and clears
  /// [syncFailingSince]. A failure sets [syncFailingSince] if it is not set
  /// yet. A partial result, and an upload the owner's choices hold back,
  /// change neither clock.
  void _recordClocks(SyncRunOutcome outcome) {
    final at = _now();
    final Future<void> write;
    switch (outcome) {
      case SyncAccepted(partial: false) || SyncNothingNew():
        lastSyncDone.value = at;
        syncFailingSince.value = null;
        write = _clocks?.saveSyncDone(at) ?? Future<void>.value();
      case SyncFailed(held: false, cause: SyncFailureCause.bluetoothOff):
      case SyncFailed(held: false, cause: SyncFailureCause.permissionMissing):
        // No strap was attempted: the radio state is not a sync clock.
        return;
      case SyncFailed(held: false) when syncFailingSince.value == null:
        syncFailingSince.value = at;
        write = _clocks?.saveFailingSince(at) ?? Future<void>.value();
      default:
        return;
    }
    unawaited(
      write.catchError(
        (Object e) => syncLog('• sync time not saved', error: e),
      ),
    );
  }

  /// Records a refusal without touching the active run's snapshot.
  SyncRunOutcome _refuse(String message) {
    syncLog('✗ $message');
    _state = message;
    return SyncFailed(message);
  }

  bool _fail(String message) {
    syncLog('✗ $message');
    _state = message;
    return false;
  }
}

/// Tallies the workout pair across the accepted parts of one send.
class _RelinkTally {
  bool marked = false;
  bool clean = true;

  void add(PendingUpload part, IngestResult result) {
    marked = marked || part.pairMarked;
    for (final code in workoutPairCodes) {
      final type = result.types[code];
      if (type == null) continue;
      if (type.status != IngestStatus.accepted || type.typeRejected) {
        clean = false;
      }
    }
  }

  /// A marked pair, accepted whole.
  bool get done => marked && clean;
}
