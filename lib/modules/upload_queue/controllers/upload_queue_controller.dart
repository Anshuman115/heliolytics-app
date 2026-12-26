import 'dart:async';
import 'dart:math' as math;

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/error_messages.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/sync/pending_upload.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/data/services/sync/upload_network_gate.dart';
import 'package:heliolytics/data/services/storage/upload_preferences_storage.dart';

/// The Upload queue states: the ones OpenPencil draws, in manifest order, and
/// [blocked] and [signedOut], which have no frame of their own and reuse the
/// failed page's parts.
enum UploadQueueState {
  blocked,
  empty,
  failed,
  loading,
  offline,
  sent,
  signedOut,
  threeWaiting,
  uploading,
  wifiOnly,
}

/// One of the two switches on the page.
enum UploadChoice { wifiOnly, afterSync }

/// Where one waiting part is in the send.
enum UploadNightStatus { waiting, sending }

/// One row: a waiting part, its size and the IST day of when it was frozen
/// on the phone. The part does not know its kinds of data, so none are shown.
class UploadNightRow {
  const UploadNightRow({
    required this.dayKey,
    required this.bytes,
    required this.status,
  });

  /// The IST day key, `YYYY-MM-DD`; null when the saved part carries no time.
  final String? dayKey;

  /// The size of the part in bytes.
  final int bytes;

  final UploadNightStatus status;
}

/// One dot in the hero.
enum UploadHeroDot { sent, active, waiting, empty }

/// Strap › Upload queue: what waits on the phone, the send that is running,
/// and what stopped it.
///
/// Everything comes from what the phone holds. [SyncOrchestratorService]
/// gives whether an upload waits, its parts (size and when each was frozen),
/// how much of the send the server confirmed, the run's phase and failure,
/// and the retry. [ConnectivityState] says offline. The two upload choices
/// are saved by [UploadPreferencesStorage] and the connection comes from
/// [UploadNetworkGate], which is also what holds the sync's upload. The page
/// never starts an upload when it loads.
class UploadQueueController extends GetxController {
  UploadQueueController({
    required SyncOrchestratorService sync,
    required ConnectivityState connectivity,
    required UploadPreferencesStorage preferences,
    required UploadNetworkGate network,
    required ServerConnection server,
  }) : _sync = sync,
       _connectivity = connectivity,
       _preferences = preferences,
       _network = network,
       _server = server;

  static const String _logTag = 'upload-queue';

  /// The share of bytes sent from which the page says it is almost there.
  static const double almostThereShare = 0.60;

  /// How many dots the hero draws.
  static const int heroDotCount = 3;

  final SyncOrchestratorService _sync;
  final ConnectivityState _connectivity;
  final UploadPreferencesStorage _preferences;
  final UploadNetworkGate _network;
  final ServerConnection _server;

  /// The first read's state; the rest of the page follows the sync service.
  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// How many parts the last upload started here sent; null until one lands
  /// and again after [dismissSent].
  final RxnInt sentNights = RxnInt();

  /// True while an upload started here runs.
  final RxBool sending = false.obs;

  /// Why the last tap here sent nothing, when the run does not report it;
  /// null otherwise, and again once any run ends.
  final RxnString refusal = RxnString();

  /// The choice whose last save failed; null once one is saved.
  final Rxn<UploadChoice> unsaved = Rxn<UploadChoice>();

  Future<void>? _sendInFlight;
  late final Worker _runEnds;

  @override
  void onInit() {
    super.onInit();
    _runEnds = ever(_sync.run, (run) {
      if (run.hasEnded) refusal.value = null;
    });
    unawaited(load());
  }

  @override
  void onClose() {
    _runEnds.dispose();
    super.onClose();
  }

  /// Reads the saved upload and the connection. This only reads; it never
  /// sends anything.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    await _sync.restorePending();
    await _readConnection();
    status.value = LoadStatus.ready;
  }

  Future<void> _readConnection() async {
    try {
      await _network.refresh();
    } catch (error) {
      AppLogger.instance.log(
        'Connection read failed',
        tag: _logTag,
        error: error,
      );
    }
  }

  /// The state OpenPencil draws. The first match wins:
  /// 1. the first read is running,
  /// 2. a send is running with an upload waiting,
  /// 3. nothing waits but kept uploads are blocked,
  /// 4. a send started here landed and nothing waits,
  /// 5. an upload waits and the server refused this phone's sign-in,
  /// 6. an upload waits and the phone is offline,
  /// 7. an upload waits, Wi-Fi only is on and the phone is on mobile data,
  /// 8. an upload waits and the last send failed,
  /// 9. an upload waits,
  /// 10. nothing waits.
  ///
  /// Blocked uploads never count as waiting or as uploaded, so a page with
  /// only blocked uploads is never empty or sent. When some wait besides the
  /// blocked ones, the page keeps the waiting state and adds the blocked
  /// notice.
  UploadQueueState get state {
    if (status.value == LoadStatus.loading) return UploadQueueState.loading;
    if (uploadingNow) return UploadQueueState.uploading;
    if (!hasPending && hasBlocked) return UploadQueueState.blocked;
    if (!hasPending && sentNights.value != null) return UploadQueueState.sent;
    if (!hasPending) return UploadQueueState.empty;
    if (_server.status.value == ServerStatus.signedOut) {
      return UploadQueueState.signedOut;
    }
    if (_connectivity.offline.value) return UploadQueueState.offline;
    if (waitingForWifi) return UploadQueueState.wifiOnly;
    if (lastSendFailed) return UploadQueueState.failed;
    return UploadQueueState.threeWaiting;
  }

  PendingUploadSummary get summary => _sync.pendingSummary.value;

  /// True while an upload is held on the phone.
  bool get hasPending => summary.hasPending;

  /// True while kept uploads are blocked: the server or the account refused
  /// them and they are never sent again. They stay saved on the phone.
  bool get hasBlocked => summary.hasBlocked;

  /// How many kept uploads are blocked.
  int get blockedParts => summary.blockedParts;

  /// The bytes of the blocked uploads.
  int get blockedBytes => summary.blockedBytes;

  /// The code of the newest blocked upload; null when none is blocked.
  String? get blockedCode => summary.blockedCode;

  bool get uploadingNow => hasPending && _sync.run.value.isUploading;

  /// True when the last send stopped with the upload still on the phone. An
  /// upload that waits by the owner's upload choices did not fail.
  bool get lastSendFailed {
    final run = _sync.run.value;
    final outcome = run.outcome;
    return hasPending &&
        !run.isRunning &&
        outcome is SyncFailed &&
        !outcome.isWaiting;
  }

  /// Why the last send failed, when the server did not refuse the data; null
  /// when it did.
  String? get sendError {
    final outcome = _sync.run.value.outcome;
    if (outcome is! SyncFailed || _refused(outcome)) return null;
    return outcome.message;
  }

  static bool _refused(SyncFailed outcome) =>
      outcome.requestRejected ||
      outcome.isBlocked ||
      switch (outcome.failureType) {
        ApiFailureType.unauthorized ||
        ApiFailureType.forbidden ||
        ApiFailureType.notFound ||
        ApiFailureType.conflict ||
        ApiFailureType.clientError => true,
        _ => false,
      };

  /// True while an upload waits, Wi-Fi only is on and the phone is on mobile
  /// data.
  bool get waitingForWifi =>
      hasPending &&
      _preferences.wifiOnly.value &&
      _network.connection.value == UploadConnection.mobile;

  /// How many frozen parts still wait on the phone.
  int get pendingParts => summary.parts;

  /// The bytes kept on the phone.
  int get waitingBytes => summary.bytes;

  /// The bytes the current send started with.
  int get totalBytes => summary.totalBytes;

  /// The bytes of the current send the server confirmed.
  int get sentBytes => summary.sentBytes;

  /// The share of the current send the server confirmed, 0 to 1.
  double get sentShare => summary.totalBytes == 0
      ? 0
      : (summary.sentBytes / summary.totalBytes).clamp(0, 1).toDouble();

  /// True from [almostThereShare] of the bytes on.
  bool get almostThere => uploadingNow && sentShare >= almostThereShare;

  /// The rows the list draws: one per waiting part in send order, the first
  /// marked sending while an upload runs. Empty when nothing waits.
  List<UploadNightRow> get rows {
    final sending = uploadingNow;
    final items = summary.items;
    return [
      for (var i = 0; i < items.length; i++)
        UploadNightRow(
          dayKey: _dayOf(items[i].savedAt),
          bytes: items[i].bytes,
          status: sending && i == 0
              ? UploadNightStatus.sending
              : UploadNightStatus.waiting,
        ),
    ];
  }

  static String? _dayOf(DateTime? at) =>
      at == null ? null : dayKeyFor(istWallClock(at));

  /// The number the hero draws: parts still to send, or 0.
  int get nightsLeft => summary.parts;

  /// How many nights the last send stopped on: one while it failed.
  int get failedCount => lastSendFailed ? 1 : 0;

  /// The oldest waiting part's local day, for the hero foot; null when no
  /// waiting part carries a time.
  String? get oldestNightDate {
    return _dayOf(summary.oldestAt);
  }

  /// When the server last confirmed any data in this app run; null before.
  DateTime? get lastSentAt {
    DateTime? latest;
    for (final entry in _sync.kinds.value.entries) {
      final at = entry.lastGoodAt;
      if (at != null && (latest == null || at.isAfter(latest))) latest = at;
    }
    return latest;
  }

  /// The dots in the hero, left to right.
  List<UploadHeroDot> get heroDots {
    return switch (state) {
      UploadQueueState.empty || UploadQueueState.loading => List.filled(
        heroDotCount,
        UploadHeroDot.empty,
      ),
      UploadQueueState.blocked => List.filled(
        math.min(blockedParts, heroDotCount),
        UploadHeroDot.empty,
      ),
      UploadQueueState.sent => List.filled(heroDotCount, UploadHeroDot.sent),
      UploadQueueState.uploading => _summaryDots(),
      _ => List.filled(
        math.min(pendingParts, heroDotCount),
        UploadHeroDot.waiting,
      ),
    };
  }

  List<UploadHeroDot> _summaryDots() {
    final dots = <UploadHeroDot>[if (sentBytes > 0) UploadHeroDot.sent];
    if (dots.length < heroDotCount) dots.add(UploadHeroDot.active);
    for (var i = 1; i < pendingParts && dots.length < heroDotCount; i++) {
      dots.add(UploadHeroDot.waiting);
    }
    return dots;
  }

  /// The Wi-Fi only choice.
  bool get wifiOnly => _preferences.wifiOnly.value;

  /// The upload after sync choice.
  bool get uploadAfterSync => _preferences.afterSync.value;

  /// Sends the waiting upload through the sync service's retry, which uses no
  /// strap and no new fetch. A second call while one runs returns the open
  /// one. Nothing waiting sends nothing, and neither does an upload held for
  /// Wi-Fi: that one goes with [uploadOnMobileData]. A refused or failed send
  /// leaves the upload waiting and the page in the failed or offline state the
  /// sync service reports; the same bytes are sent on the next call.
  Future<void> uploadNow() {
    if (waitingForWifi) return Future<void>.value();
    return _start(useMobileDataOnce: false);
  }

  /// Sends the waiting upload now over mobile data, once; Wi-Fi only stays on.
  Future<void> uploadOnMobileData() => _start(useMobileDataOnce: true);

  Future<void> _start({required bool useMobileDataOnce}) {
    final open = _sendInFlight;
    if (open != null) return open;
    if (!hasPending) return Future<void>.value();
    sentNights.value = null;
    refusal.value = null;
    sending.value = true;
    final call = _send(useMobileDataOnce).whenComplete(() {
      _sendInFlight = null;
      sending.value = false;
    });
    _sendInFlight = call;
    return call;
  }

  Future<void> _send(bool useMobileDataOnce) async {
    final waiting = pendingParts;
    final blockedBefore = blockedParts;
    try {
      final outcome = await _sync.retryLastUpload(
        useMobileDataOnce: useMobileDataOnce,
      );
      // A part leaves the queue by being sent or by being blocked, so the
      // sent ones are the rest. A send that ended on a block still sent the
      // parts ahead of it.
      final landed =
          outcome is SyncAccepted ||
          (outcome is SyncFailed && outcome.isBlocked);
      final sent = waiting - blockedParts + blockedBefore;
      if (landed && !hasPending && sent > 0) sentNights.value = sent;
      // A refusal is not published on the run, so the page says it itself.
      if (outcome is SyncFailed &&
          !outcome.isWaiting &&
          !identical(outcome, _sync.run.value.outcome)) {
        refusal.value = outcome.message;
      }
    } catch (error) {
      refusal.value = friendlyError(error).message;
      AppLogger.instance.log('Upload failed', tag: _logTag, error: error);
    }
  }

  /// Hides the uploaded toast and shows the empty page.
  void dismissSent() => sentNights.value = null;

  /// Keeps the Wi-Fi only choice; false when it could not be saved.
  Future<bool> setWifiOnly(bool value) =>
      _save(UploadChoice.wifiOnly, () => _preferences.setWifiOnly(value));

  /// Keeps the upload after sync choice; false when it could not be saved.
  Future<bool> setUploadAfterSync(bool value) =>
      _save(UploadChoice.afterSync, () => _preferences.setAfterSync(value));

  Future<bool> _save(UploadChoice choice, Future<void> Function() write) async {
    unsaved.value = null;
    try {
      await write();
      return true;
    } catch (error) {
      unsaved.value = choice;
      AppLogger.instance.log(
        'Upload queue preference failed',
        tag: _logTag,
        error: error,
      );
      return false;
    }
  }
}
