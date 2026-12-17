import 'dart:async';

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

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
    _offline = _connectivity.offline.listen((offline) {
      if (!offline) unawaited(sendPending());
    });
  }

  @override
  void onClose() {
    unawaited(_offline?.cancel());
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
    return _now().difference(at) >= const Duration(minutes: dimAfterAnsweredMin);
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
      if (owed && (checkIn.value?.isScored ?? false)) {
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
    if (queued.value && !_connectivity.offline.value) await sendPending();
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

  /// Sends the answer the phone kept, once the connection is back.
  Future<void> sendPending() async {
    if (saving.value || _connectivity.offline.value) return;
    final pending = await _pending.read();
    if (pending == null || pending.dayKey != _dayKey) return;
    queued.value = false;
    selected.value = pending.score;
    await _save(pending.score);
  }

  Future<void> _save(int value) async {
    if (saving.value) return;
    selected.value = value;
    if (_connectivity.offline.value) {
      await _pending.save(_dayKey, value);
      queued.value = true;
      saveFailed.value = false;
      return;
    }
    saving.value = true;
    saveFailed.value = false;
    try {
      await _service.save(_dayKey, value);
      checkIn.value = CheckIn(
        dayKey: _dayKey,
        score: value,
        answeredAt: _now(),
      );
      queued.value = false;
      await _pending.clear();
    } catch (error) {
      AppLogger.instance.log(
        'Today check-in save failed',
        tag: 'today',
        error: error,
      );
      saveFailed.value = true;
    } finally {
      saving.value = false;
    }
  }
}
