import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/check_in.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/check_ins_service.dart';
import 'package:heliolytics/app/data/services/storage/check_in_pending_storage.dart';

/// The check-in card states OpenPencil draws (`today/check-in`).
enum CheckInPhase {
  howDoYouFeel,
  answered,
  editAnswer,
  doneAndDimmed,
  saveFailed,
  saving,
  offlineQueued,
  loadFailed,
}

/// Today's How do you feel card: reads the stored answer, writes a new one and
/// keeps it on the phone until the network can take it.
class CheckInController extends GetxController {
  CheckInController({
    required CheckInsService service,
    required ConnectivityState connectivity,
    required CheckInPendingStorage pending,
    String? dayKey,
    DateTime Function()? now,
  }) : _service = service,
       _connectivity = connectivity,
       _pending = pending,
       _now = now ?? DateTime.now {
    _dayKey = dayKey ?? todayDayKey(now: _now());
  }

  /// The hand note slot the check-in frame carries; all its states share it.
  static const String noteSlot = 'today.check-in';

  /// The answer dims to the compact row this long after the server stored it.
  static const int dimAfterAnsweredMin = 90;

  late final String _dayKey;

  final CheckInsService _service;
  final ConnectivityState _connectivity;
  final CheckInPendingStorage _pending;
  final DateTime Function() _now;

  /// The day the card answers for.
  String get dayKey => _dayKey;

  final Rxn<CheckIn> checkIn = Rxn<CheckIn>();

  /// The answer under the finger: picked but not yet stored.
  final RxnInt selected = RxnInt();

  final RxBool loading = true.obs;
  final RxBool saving = false.obs;
  final RxBool saveFailed = false.obs;

  /// True when reading today's stored answer failed.
  final RxBool loadFailed = false.obs;

  /// True while the answer waits on the phone for the network.
  final RxBool queued = false.obs;
  final RxBool editing = false.obs;

  StreamSubscription<bool>? _offline;
  StreamSubscription<void>? _regained;
  bool _sending = false;

  @override
  void onInit() {
    super.onInit();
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
    unawaited(_offline?.cancel());
    unawaited(_regained?.cancel());
    super.onClose();
  }

  /// The score the card marks: the picked one, else the stored one.
  int? get score => selected.value ?? checkIn.value?.score;

  /// When the server stored the answer.
  DateTime? get answeredAt => checkIn.value?.answeredAt;

  /// True once an answer is old enough for the compact row.
  bool get isDimmed {
    final at = answeredAt;
    if (at == null || editing.value) return false;
    return _now().difference(at) >=
        const Duration(minutes: dimAfterAnsweredMin);
  }

  /// The state OpenPencil names, strongest first: saving, save failed, queued,
  /// editing, an answer, a failed read, no answer.
  CheckInPhase get phase {
    if (saving.value) return CheckInPhase.saving;
    if (saveFailed.value) return CheckInPhase.saveFailed;
    if (queued.value) return CheckInPhase.offlineQueued;
    if (editing.value) return CheckInPhase.editAnswer;
    if (checkIn.value?.isScored ?? false) {
      return isDimmed ? CheckInPhase.doneAndDimmed : CheckInPhase.answered;
    }
    if (loadFailed.value) return CheckInPhase.loadFailed;
    return CheckInPhase.howDoYouFeel;
  }

  /// Reads the answer owed to the server and today's stored answer.
  Future<void> load() async {
    loading.value = true;
    loadFailed.value = false;
    final pending = await _pending.read();
    final owed = pending != null && pending.dayKey == _dayKey;
    if (owed) {
      queued.value = true;
      selected.value = pending.score;
    }
    try {
      checkIn.value = await _service.fetchDay(_dayKey);
      if (owed && checkIn.value?.score == pending.score) {
        // The server already has it, so the phone no longer owes it.
        queued.value = false;
        await _pending.clear();
      }
    } on ApiException catch (error) {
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
    // The read above refreshed the saved-copy flag: a copy served from the
    // phone means the server is out of reach, so the send waits.
    if (!_connectivity.offline.value) await sendPending();
  }

  /// Marks [value] on the Feel scale and stores it.
  void answer(int value) {
    selected.value = value;
    editing.value = false;
    unawaited(_save(value));
  }

  /// Opens the scale with the stored answer already marked.
  void beginEdit() {
    editing.value = true;
    saveFailed.value = false;
    selected.value = checkIn.value?.score;
  }

  /// Leaves the scale without writing.
  void cancelEdit() {
    editing.value = false;
    selected.value = checkIn.value?.score;
  }

  /// Writes the answer marked in the scale.
  void save() {
    final value = selected.value;
    if (value == null) return;
    editing.value = false;
    unawaited(_save(value));
  }

  /// Reads today's stored answer again after a failed read.
  void retryLoad() => unawaited(load());

  /// Tries the failed answer again.
  void retry() {
    final value = selected.value ?? checkIn.value?.score;
    if (value == null) return;
    unawaited(_save(value));
  }

  /// Sends the answer the phone kept. An answer given on an earlier day goes
  /// to that day, not to the card's. The phone drops it only once the server
  /// has stored it or refused it.
  Future<void> sendPending() async {
    if (saving.value || _sending) return;
    _sending = true;
    try {
      final pending = await _pending.read();
      if (pending == null) return;
      if (pending.dayKey == _dayKey) {
        selected.value = pending.score;
        await _save(pending.score);
      } else {
        await _sendEarlier(pending);
      }
    } finally {
      _sending = false;
    }
  }

  /// Sends an answer kept from an earlier day, with no card state: that day's
  /// card is gone.
  Future<void> _sendEarlier(({String dayKey, int score}) pending) async {
    try {
      await _service.save(pending.dayKey, pending.score);
      await _clearIfKept(pending.dayKey, pending.score);
    } on ApiException catch (error) {
      if (_isRefusal(error)) await _clearIfKept(pending.dayKey, pending.score);
      _logSaveFailed(error);
    } catch (error) {
      _logSaveFailed(error);
    }
  }

  /// Clears the kept answer unless a newer one replaced it meanwhile.
  Future<void> _clearIfKept(String dayKey, int score) async {
    final kept = await _pending.read();
    if (kept != null && kept.dayKey == dayKey && kept.score == score) {
      await _pending.clear();
    }
  }

  Future<void> _save(int value) async {
    if (saving.value) return;
    selected.value = value;
    saving.value = true;
    saveFailed.value = false;
    try {
      if (await _connectivity.hasNoConnection()) {
        await _keep(value);
        return;
      }
      await _service.save(_dayKey, value);
      checkIn.value = CheckIn(
        dayKey: _dayKey,
        score: value,
        answeredAt: _now(),
      );
      queued.value = false;
      await _clearIfOwn();
    } on DioException catch (error) {
      if (_isConnectionFailure(error)) {
        await _keep(value);
      } else {
        _logSaveFailed(error);
        saveFailed.value = true;
      }
    } on ApiException catch (error) {
      if (_isRefusal(error)) {
        queued.value = false;
        await _clearIfOwn();
      }
      _logSaveFailed(error);
      saveFailed.value = true;
    } catch (error) {
      _logSaveFailed(error);
      saveFailed.value = true;
    } finally {
      saving.value = false;
    }
  }

  /// Keeps [value] on the phone for this card's day and draws the queued card.
  Future<void> _keep(int value) async {
    await _pending.save(_dayKey, value);
    queued.value = true;
    saveFailed.value = false;
  }

  /// Clears the kept answer when it is this day's; an earlier day's answer
  /// still waits for its own send.
  Future<void> _clearIfOwn() async {
    final kept = await _pending.read();
    if (kept != null && kept.dayKey == _dayKey) await _pending.clear();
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
