import 'dart:async';
import 'dart:math' as math;

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/strap_upload_queue.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload.dart';
import 'package:heliolytics/app/data/services/sync/strap_upload_queue_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/data/services/sync/upload_network_gate.dart';
import 'package:heliolytics/app/data/services/storage/upload_preferences_storage.dart';

/// The Upload queue states OpenPencil draws, in manifest order.
enum UploadQueueState {
  empty,
  failed,
  loading,
  offline,
  sent,
  threeWaiting,
  uploading,
  wifiOnly,
}

/// Where one night is in the send.
enum UploadNightStatus { waiting, sending, sent }

/// One night row: its size and, while it is being sent, how much is across.
class UploadNightRow {
  const UploadNightRow({
    required this.night,
    required this.status,
    this.sentBytes = 0,
  });

  final UploadQueueNight night;
  final UploadNightStatus status;

  /// The bytes of this night already confirmed; 0 unless it is sending.
  final int sentBytes;

  /// How far a sending night is, 0 to 100.
  int get percent => night.bytes == 0
      ? 0
      : (sentBytes * 100 / night.bytes).round().clamp(0, 100).toInt();
}

/// One dot in the hero.
enum UploadHeroDot { sent, active, waiting, empty }

/// Strap › Upload queue: the nights waiting on the phone, the send that is
/// running, and what stopped it.
///
/// What the phone holds comes from [SyncOrchestratorService]: whether an
/// upload waits, its bytes, how much of the send the server confirmed, the
/// run's phase and failure, and the retry. [ConnectivityState] says offline.
/// The nights behind the bytes and the last nights are not held by the phone
/// and come from [StrapUploadQueueService]. The two upload choices are saved
/// by [UploadPreferencesStorage] and the connection comes from
/// [UploadNetworkGate], which is also what holds the sync's upload. The page
/// never starts an upload when it loads.
class UploadQueueController extends GetxController {
  UploadQueueController({
    required SyncOrchestratorService sync,
    required StrapUploadQueueService queue,
    required ConnectivityState connectivity,
    required UploadPreferencesStorage preferences,
    required UploadNetworkGate network,
  }) : _sync = sync,
       _queue = queue,
       _connectivity = connectivity,
       _preferences = preferences,
       _network = network;

  static const String _logTag = 'upload-queue';

  /// The share of bytes sent from which the page says it is almost there.
  static const double almostThereShare = 0.60;

  /// How many dots the hero draws.
  static const int heroDotCount = 3;

  final SyncOrchestratorService _sync;
  final StrapUploadQueueService _queue;
  final ConnectivityState _connectivity;
  final UploadPreferencesStorage _preferences;
  final UploadNetworkGate _network;

  /// The first read's state; the rest of the page follows the sync service.
  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// The nights, which the phone does not hold; null before the read and when
  /// the build serves no fixtures.
  final Rxn<StrapUploadQueue> extras = Rxn<StrapUploadQueue>();

  /// How many nights the last upload started here sent; null until one lands
  /// and again after [dismissSent].
  final RxnInt sentNights = RxnInt();

  /// True while an upload started here runs.
  final RxBool sending = false.obs;

  int _generation = 0;
  Future<void>? _sendInFlight;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the saved upload and the facts the phone does not hold. This only
  /// reads; it never sends anything. Each call is a new read; an older reply
  /// never replaces a newer one. A build that serves no fixtures, or a
  /// fixture that cannot be read, leaves [extras] null and the page shows
  /// only what the sync service holds.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    await _sync.restorePending();
    await _readConnection();
    StrapUploadQueue? read;
    try {
      read = await _queue.fetch();
    } on CapabilityUnavailable {
      read = null;
    } catch (error) {
      AppLogger.instance.log(
        'Upload queue read failed',
        tag: _logTag,
        error: error,
      );
    }
    if (generation != _generation) return;
    extras.value = read;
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
  /// 3. a send started here landed and nothing waits,
  /// 4. an upload waits and the phone is offline,
  /// 5. an upload waits, Wi-Fi only is on and the phone is on mobile data,
  /// 6. an upload waits and the last send failed,
  /// 7. an upload waits,
  /// 8. nothing waits.
  UploadQueueState get state {
    if (status.value == LoadStatus.loading) return UploadQueueState.loading;
    if (uploadingNow) return UploadQueueState.uploading;
    if (!hasPending && sentNights.value != null) return UploadQueueState.sent;
    if (!hasPending) return UploadQueueState.empty;
    if (_connectivity.offline.value) return UploadQueueState.offline;
    if (waitingForWifi) return UploadQueueState.wifiOnly;
    if (lastSendFailed) return UploadQueueState.failed;
    return UploadQueueState.threeWaiting;
  }

  PendingUploadSummary get summary => _sync.pendingSummary.value;

  /// True while an upload is held on the phone.
  bool get hasPending => summary.hasPending;

  bool get uploadingNow => hasPending && _sync.run.value.isUploading;

  /// True when the last send stopped with the upload still held.
  bool get lastSendFailed {
    final run = _sync.run.value;
    return hasPending && !run.isRunning && run.outcome is SyncFailed;
  }

  /// True while an upload waits, Wi-Fi only is on and the phone is on mobile
  /// data.
  bool get waitingForWifi =>
      hasPending &&
      _preferences.wifiOnly.value &&
      _network.connection.value == UploadConnection.mobile;

  /// The nights behind the waiting upload, newest first; empty when nothing
  /// waits or the nights are not known.
  List<UploadQueueNight> get nights =>
      hasPending ? extras.value?.nights ?? const [] : const [];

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

  /// The rows the list draws: newest first while waiting, in send order
  /// (oldest first) while uploading.
  List<UploadNightRow> get rows {
    final list = nights;
    if (list.isEmpty) return const [];
    if (uploadingNow) return _sendingRows(list.reversed.toList());
    return [
      for (final night in list)
        UploadNightRow(night: night, status: UploadNightStatus.waiting),
    ];
  }

  /// The confirmed share of the send, spread over the nights in send order:
  /// the nights it covers whole are sent, the next one is sending.
  List<UploadNightRow> _sendingRows(List<UploadQueueNight> ordered) {
    final listBytes = ordered.fold<int>(0, (sum, night) => sum + night.bytes);
    var left = (sentShare * listBytes).round();
    var marked = false;
    final rows = <UploadNightRow>[];
    for (final night in ordered) {
      final take = math.min(left, night.bytes);
      left -= take;
      final UploadNightStatus status;
      if (take >= night.bytes) {
        status = UploadNightStatus.sent;
      } else if (!marked) {
        status = UploadNightStatus.sending;
        marked = true;
      } else {
        status = UploadNightStatus.waiting;
      }
      rows.add(
        UploadNightRow(
          night: night,
          status: status,
          sentBytes: status == UploadNightStatus.sending ? take : 0,
        ),
      );
    }
    return rows;
  }

  /// The number the hero draws: parts still to send, or 0.
  int get nightsLeft => summary.parts;

  /// How many nights the last send stopped on: one while it failed.
  int get failedCount => lastSendFailed ? 1 : 0;

  /// The oldest waiting part's local day, for the hero foot; null when no
  /// waiting part carries a time.
  String? get oldestNightDate {
    final at = summary.oldestAt;
    if (at == null) return null;
    return dayKeyFor(istWallClock(at));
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
      UploadQueueState.sent => List.filled(heroDotCount, UploadHeroDot.sent),
      UploadQueueState.uploading when rows.isNotEmpty => [
        for (final row in rows.take(heroDotCount))
          switch (row.status) {
            UploadNightStatus.sent => UploadHeroDot.sent,
            UploadNightStatus.sending => UploadHeroDot.active,
            _ => UploadHeroDot.waiting,
          },
      ],
      UploadQueueState.uploading => _summaryDots(),
      _ => List.filled(
        math.min(pendingParts, heroDotCount),
        UploadHeroDot.waiting,
      ),
    };
  }

  List<UploadHeroDot> _summaryDots() {
    final dots = <UploadHeroDot>[
      if (sentBytes > 0) UploadHeroDot.sent,
    ];
    if (dots.length < heroDotCount) dots.add(UploadHeroDot.active);
    for (var i = 1; i < pendingParts && dots.length < heroDotCount; i++) {
      dots.add(UploadHeroDot.waiting);
    }
    return dots;
  }

  /// The last seven nights, today last; empty when they are not known.
  List<UploadQueueDay> get lastNights => extras.value?.lastNights ?? const [];

  /// True when the server holds every one of the last nights.
  bool get allNightsSent =>
      lastNights.isNotEmpty && lastNights.every((day) => day.sent);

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
    try {
      final outcome = await _sync.retryLastUpload(
        useMobileDataOnce: useMobileDataOnce,
      );
      if (outcome is SyncAccepted && !hasPending && waiting > 0) {
        sentNights.value = waiting;
      }
    } catch (error) {
      AppLogger.instance.log('Upload failed', tag: _logTag, error: error);
    }
  }

  /// Hides the uploaded toast and shows the empty page.
  void dismissSent() => sentNights.value = null;

  /// Keeps the Wi-Fi only choice; false when it could not be saved.
  Future<bool> setWifiOnly(bool value) =>
      _save(() => _preferences.setWifiOnly(value));

  /// Keeps the upload after sync choice; false when it could not be saved.
  Future<bool> setUploadAfterSync(bool value) =>
      _save(() => _preferences.setAfterSync(value));

  Future<bool> _save(Future<void> Function() write) async {
    try {
      await write();
      return true;
    } catch (error) {
      AppLogger.instance.log(
        'Upload queue preference failed',
        tag: _logTag,
        error: error,
      );
      return false;
    }
  }
}
