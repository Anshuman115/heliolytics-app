import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/check_in.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/check_ins_service.dart';
import 'package:heliolytics/data/services/storage/check_in_pending_storage.dart';

/// The check-in card states OpenPencil draws (`today/check-in`).
enum CheckInPhase {
  howDoYouFeel,
  answered,
  saveFailed,
  saving,
  offlineQueued,
  loadFailed,
}

/// Today's How do you feel card: reads the stored answer, writes a new one and
/// keeps it on the phone until the network can take it.
///
/// A tap writes straight away. Taps made while a write is in flight replace
/// the score to send, so the newest choice wins and an older reply cannot
/// restore itself. Tapping the score already on screen writes nothing.
class CheckInController extends GetxController {
  CheckInController({
    required CheckInsService service,
    required ConnectivityState connectivity,
    required CheckInPendingStorage pending,
    String? dayKey,
    RxString? today,
    DateTime Function()? now,
  }) : _service = service,
       _connectivity = connectivity,
       _pending = pending,
       _today = today,
       _now = now ?? DateTime.now {
    _dayKey = dayKey ?? todayDayKey(now: _now());
  }

  /// The hand note slot the check-in frame carries; all its states share it.
  static const String noteSlot = 'today.check-in';

  late String _dayKey;

  /// The IST day, which moves the card on at midnight.
  final RxString? _today;
  Worker? _newDay;

  final CheckInsService _service;
  final ConnectivityState _connectivity;
  final CheckInPendingStorage _pending;
  final DateTime Function() _now;

  /// The day the card answers for.
  String get dayKey => _dayKey;

  final Rxn<CheckIn> checkIn = Rxn<CheckIn>();

  /// The answer under the finger: the newest choice.
  final RxnInt selected = RxnInt();

  final RxBool loading = true.obs;
  final RxBool saving = false.obs;
  final RxBool saveFailed = false.obs;

  /// True when reading today's stored answer failed.
  final RxBool loadFailed = false.obs;

  /// True while the answer waits on the phone for the network.
  final RxBool queued = false.obs;

  StreamSubscription<bool>? _offline;
  StreamSubscription<void>? _regained;

  /// One writer at a time; a tap made meanwhile only replaces the score.
  bool _writing = false;

  /// A tap landed while the writer was busy.
  bool _dirty = false;

  /// Counts the answers the wearer picked, so a read that started before one
  /// cannot draw an older answer over it.
  int _revision = 0;

  @override
  void onInit() {
    super.onInit();
    final today = _today;
    if (today != null) _newDay = ever<String>(today, _onNewDay);
    unawaited(load());
    _offline = _connectivity.offline.listen((offline) {
      if (!offline) unawaited(sendPending());
    });
    _regained = _connectivity.connectionRegained.listen(
      (_) => unawaited(sendPending()),
      onError: (Object error) => AppLogger.instance.log(
        'Today check-in connectivity failed',
        tag: 'today',
        error: error,
      ),
    );
  }

  @override
  void onClose() {
    _newDay?.dispose();
    unawaited(_offline?.cancel());
    unawaited(_regained?.cancel());
    super.onClose();
  }

  /// A new day asks again: yesterday's answer stays owed to yesterday.
  void _onNewDay(String day) {
    if (day == _dayKey) return;
    _dayKey = day;
    _revision++;
    checkIn.value = null;
    selected.value = null;
    saveFailed.value = false;
    queued.value = false;
    unawaited(load());
  }

  /// The score the card marks: the newest choice, else the stored one.
  int? get score => selected.value ?? checkIn.value?.score;

  /// When the server stored the answer.
  DateTime? get answeredAt => checkIn.value?.answeredAt;

  /// The state OpenPencil names, strongest first: saving, save failed, queued,
  /// an answer, a failed read, no answer.
  CheckInPhase get phase {
    if (saving.value) return CheckInPhase.saving;
    if (saveFailed.value) return CheckInPhase.saveFailed;
    if (queued.value) return CheckInPhase.offlineQueued;
    if (checkIn.value?.isScored ?? false) return CheckInPhase.answered;
    if (loadFailed.value) return CheckInPhase.loadFailed;
    return CheckInPhase.howDoYouFeel;
  }

  /// Reads the answer owed to the server and today's stored answer.
  Future<void> load() async {
    loading.value = true;
    loadFailed.value = false;
    final revision = _revision;
    final day = _dayKey;
    final owed = (await _pending.read())[day];
    if (day != _dayKey) return;
    if (owed != null && selected.value == null) {
      selected.value = owed;
      queued.value = true;
    }
    try {
      final fetched = await _service.fetchDay(day);
      final local = selected.value;
      final kept = (await _pending.read())[day];
      // The day moved on while this read ran; the newer read owns the card.
      if (day != _dayKey) return;
      // A choice picked while this read ran, or an answer the phone still
      // owes, is newer than the reply: do not draw the older score.
      if (_revision == revision && (local == null || fetched.score == local)) {
        checkIn.value = fetched;
        if (kept != null && fetched.score == kept) {
          queued.value = false;
          await _clearIfKept(day, kept);
        }
      }
    } on ApiException catch (error) {
      if (day != _dayKey) return;
      if (!error.isUnservedRoute) {
        loadFailed.value = true;
        AppLogger.instance.log(
          'Today check-in failed',
          tag: 'today',
          error: error,
        );
      }
    } catch (error) {
      loadFailed.value = true;
      AppLogger.instance.log(
        'Today check-in failed',
        tag: 'today',
        error: error,
      );
    }
    loading.value = false;
    // A reply served from the phone means the server is out of reach, so the
    // send waits for the connection instead of failing the choice.
    if (!_connectivity.offline.value) await sendPending();
  }

  /// Marks [value] on the Feel scale and stores it. Tapping the score already
  /// on screen does nothing.
  void answer(int value) {
    if (value < 1 || value > 5) return;
    final current = score;
    if (value == current && !saveFailed.value && !queued.value) return;
    selected.value = value;
    saveFailed.value = false;
    _revision++;
    unawaited(sendPending());
  }

  /// Reads today's stored answer again after a failed read.
  void retryLoad() {
    if (loadFailed.value) unawaited(load());
  }

  /// Tries the failed answer again.
  void retry() {
    final value = score;
    if (value == null) return;
    saveFailed.value = false;
    _revision++;
    unawaited(sendPending());
  }

  /// Sends the newest answer for today, then any answer an earlier day still
  /// owes. One writer at a time; a tap made during a send replaces the score
  /// that the next pass writes.
  Future<void> sendPending() async {
    if (_writing) {
      _dirty = true;
      return;
    }
    _writing = true;
    try {
      do {
        _dirty = false;
        await _sendToday();
        if (!queued.value) await _sendEarlier();
      } while (_dirty);
    } finally {
      _writing = false;
    }
  }

  /// Writes the newest choice for this card's day, coalescing taps made while
  /// a request is in flight.
  Future<void> _sendToday() async {
    final day = _dayKey;
    if (selected.value == null) {
      final owed = (await _pending.read())[day];
      if (day != _dayKey) return;
      if (owed != null) {
        selected.value = owed;
        queued.value = true;
      }
    }
    while (day == _dayKey) {
      final desired = selected.value;
      if (desired == null) return;
      final stored = checkIn.value?.score;
      if (stored == desired && !queued.value && !saveFailed.value) {
        // The server already has this answer; drop any copy left by a crash.
        await _clearIfKept(day, desired);
        return;
      }
      saving.value = true;
      try {
        // Keep the choice before the request, so a restart still owes it.
        await _pending.save(day, desired);
        saveFailed.value = false;
        try {
          if (await _connectivity.hasNoConnection()) {
            queued.value = true;
            return;
          }
          await _service.save(day, desired);
          await _clearIfKept(day, desired);
          if (day != _dayKey) return;
          // Record what the server now has, even when a newer tap is waiting:
          // the next pass compares against this score, not the one it replaced.
          checkIn.value = CheckIn(
            dayKey: day,
            score: desired,
            answeredAt: _now(),
          );
          queued.value = false;
          if (selected.value == desired) return;
          // A newer choice arrived while the request ran; send that one too.
        } on DioException catch (error) {
          if (_isConnectionFailure(error)) {
            // The server may still hold the score from before this write;
            // queued keeps the next pass from treating it as the new choice.
            queued.value = true;
            if (selected.value == desired) return;
            continue;
          }
          await _dropFailed(desired, error);
          return;
        } on ApiException catch (error) {
          await _dropFailed(desired, error);
          return;
        } catch (error) {
          await _dropFailed(desired, error);
          return;
        }
      } finally {
        saving.value = false;
      }
    }
  }

  /// Sends answers kept for earlier days, each to its own day and with no card
  /// state. The phone drops one only once the server stored or refused it.
  Future<void> _sendEarlier() async {
    final owed = await _pending.read();
    for (final entry in owed.entries) {
      if (entry.key == _dayKey) continue;
      try {
        await _service.save(entry.key, entry.value);
        await _clearIfKept(entry.key, entry.value);
      } on DioException catch (error) {
        if (_isConnectionFailure(error)) return;
        AppLogger.instance.log(
          'Today check-in earlier save failed',
          tag: 'today',
          error: error,
        );
      } on ApiException catch (error) {
        if (_isRefusal(error)) await _clearIfKept(entry.key, entry.value);
        AppLogger.instance.log(
          'Today check-in earlier save failed',
          tag: 'today',
          error: error,
        );
      } catch (error) {
        AppLogger.instance.log(
          'Today check-in earlier save failed',
          tag: 'today',
          error: error,
        );
      }
    }
  }

  /// Clears the kept answer unless a newer one replaced it meanwhile.
  Future<void> _clearIfKept(String dayKey, int score) async {
    final kept = (await _pending.read())[dayKey];
    if (kept == score) await _pending.clear(dayKey);
  }

  /// A save the server would not take. A refusal drops the copy, because it
  /// can never be stored; any other failure keeps it, so a restart or Retry
  /// can still send the choice.
  Future<void> _dropFailed(int desired, Object error) async {
    if (error is ApiException && _isRefusal(error)) {
      await _clearIfKept(_dayKey, desired);
    }
    queued.value = false;
    saveFailed.value = true;
    _logSaveFailed(error);
  }

  /// A failure with no reply from the server: the answer was not refused, so
  /// it waits for the connection.
  static bool _isConnectionFailure(DioException error) {
    if (error.response != null) return false;
    return switch (error.type) {
      DioExceptionType.connectionError ||
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => true,
      _ => false,
    };
  }

  /// The server answered that this answer can never be stored: a 4xx about
  /// the request itself. A refused key, a rate limit or a route the server
  /// does not serve yet may pass, so those keep the answer.
  static bool _isRefusal(ApiException error) {
    final status = error.statusCode;
    if (status == null || status < 400 || status >= 500) return false;
    if (error.isUnservedRoute) return false;
    return status != 401 && status != 403 && status != 408 && status != 429;
  }

  static void _logSaveFailed(Object error) => AppLogger.instance.log(
    'Today check-in save failed',
    tag: 'today',
    error: error,
  );
}
