import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/deleted_sleep.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';

/// The Delete sleep states OpenPencil draws, in the order the page picks them.
///
/// The night route draws the delete sheet over the Night page; the list route
/// draws the deleted sessions. Both routes share this controller, so the
/// priority runs through the route's own reads first and then through the
/// states of that route.
enum DeleteSleepState {
  /// The route's read is pending.
  loading,

  /// The route's read failed.
  error,

  /// OpenPencil 04: the delete failed and the sheet stays, with its edits kept.
  deleteFailed,

  /// OpenPencil 01: the delete landed and the toast offers undo.
  deletedUndo,

  /// OpenPencil 03: the restore sheet is open over the list.
  restoreConfirm,

  /// OpenPencil 06: a restore just landed, with its toast.
  restored,

  /// OpenPencil 05: the list is empty.
  nothingDeleted,

  /// OpenPencil 00: the delete sheet over the Night page.
  confirm,

  /// OpenPencil 02: the deleted sessions.
  list,
}

/// Sleep › Delete sleep and Sleep › Deleted sleep: the soft delete of one
/// night, its undo, and the list of sessions still restorable.
///
/// The page state priority is: loading, error, delete failed, deleted with
/// undo, restore sheet, restored, nothing deleted, delete sheet and the list.
/// The delete sheet comes before the list because the night route always
/// opens on the sheet.
///
/// The night route carries the night's day key and the session id; the list
/// route carries neither. The night's card reads the same source as the Night
/// page, so the two never disagree about one night.
class DeleteSleepController extends GetxController {
  DeleteSleepController({
    required SleepService sleep,
    required TrendsService trends,
    this.dayKey,
    this.sleepId,
    DateTime Function()? now,
  }) : _sleep = sleep,
       _trends = trends,
       _now = now ?? DateTime.now;

  /// The days a deleted session stays restorable.
  static const int restoreHoldDays = 7;

  static final DateFormat _titleFormat = DateFormat('EEE d MMM');

  /// The night the sheet deletes, when the route is the night route.
  final String? dayKey;

  /// The session the sheet deletes; null on the list route.
  final String? sleepId;

  final SleepService _sleep;
  final TrendsService _trends;
  final DateTime Function() _now;

  final Rx<LoadStatus> nightStatus = LoadStatus.loading.obs;
  final Rx<LoadStatus> listStatus = LoadStatus.loading.obs;
  final Rxn<SleepDaySummary> summary = Rxn<SleepDaySummary>();
  final Rxn<DeletedSleepList> deleted = Rxn<DeletedSleepList>();

  final RxBool deleting = false.obs;
  final RxBool deleteFailed = false.obs;
  final Rxn<ApiException> deleteError = Rxn<ApiException>();

  /// True once the night is soft deleted, until it is restored.
  final RxBool nightDeleted = false.obs;

  final RxBool restored = false.obs;
  final RxBool restoring = false.obs;
  final RxBool restoreFailed = false.obs;
  final Rxn<ApiException> restoreError = Rxn<ApiException>();

  /// The deleted session whose restore sheet is open.
  final Rxn<DeletedSleep> selected = Rxn<DeletedSleep>();

  /// The session the last restore put back, so the toast can name its day.
  final Rxn<DeletedSleep> lastRestored = Rxn<DeletedSleep>();

  int _nightSeq = 0;
  int _listSeq = 0;
  int _deleteSeq = 0;
  int _restoreSeq = 0;

  /// True on the delete sheet route, which names the night's day.
  bool get isNight => dayKey != null;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads what the route draws: the night for the sheet, the deleted list for
  /// the deleted sleep page.
  Future<void> load() async {
    restored.value = false;
    restoreFailed.value = false;
    if (isNight) {
      await _readNight();
    } else {
      await _readList();
    }
  }

  /// The state of the route, in the priority order above.
  DeleteSleepState get pageState {
    final status = isNight ? nightStatus.value : listStatus.value;
    switch (status) {
      case LoadStatus.loading:
        return DeleteSleepState.loading;
      case LoadStatus.failed:
        return DeleteSleepState.error;
      case LoadStatus.ready:
        break;
    }
    if (isNight) {
      if (deleteFailed.value) return DeleteSleepState.deleteFailed;
      if (nightDeleted.value) return DeleteSleepState.deletedUndo;
      return DeleteSleepState.confirm;
    }
    if (selected.value != null) return DeleteSleepState.restoreConfirm;
    if (restored.value) return DeleteSleepState.restored;
    if (count == 0) return DeleteSleepState.nothingDeleted;
    return DeleteSleepState.list;
  }

  /// `Mon 30 Nov` for the night the sheet deletes.
  String get title {
    final key = dayKey;
    if (key == null) return '';
    try {
      return _titleFormat.format(dayKeyToDate(key));
    } on FormatException {
      return key;
    }
  }

  int? get score => summary.value?.score;

  int? get sleptMins => summary.value?.totalMins;

  int? get efficiencyPct => summary.value?.efficiencyPct;

  /// The sleep score move against the prior 30 days, signed.
  int? get scoreDelta => summary.value?.vsPrior30Score;

  int? get inBedMins => summary.value?.inBedMins;

  int? get wakeEvents => summary.value?.wakeEvents;

  int get naps => summary.value?.naps ?? 0;

  int? get deepMins => summary.value?.deepMins;

  int? get remMins => summary.value?.remMins;

  int? get lightMins => summary.value?.lightMins;

  int? get awakeMins => summary.value?.awakeMins;

  DateTime? get startedAt => summary.value?.startedAt;

  DateTime? get endedAt => summary.value?.endedAt;

  List<SleepSession> get napSessions =>
      summary.value?.napSessions ?? const <SleepSession>[];

  /// The deleted sessions the list draws, newest delete first.
  List<DeletedSleep> get items =>
      deleted.value?.items ?? const <DeletedSleep>[];

  /// How many sessions wait to be restored, as the server counts them.
  int get count => deleted.value?.count ?? 0;

  /// True when the list holds nothing to restore.
  bool get isEmpty => count == 0;

  /// Whole days left to restore [item]; null once its hold has ended.
  int? daysLeft(DeletedSleep item) => item.daysLeftAt(_now());

  /// The seven dots of [item]'s row: one filled for each day left.
  List<bool> restoreDots(DeletedSleep item) {
    final left = daysLeft(item) ?? 0;
    return [for (var day = 0; day < restoreHoldDays; day++) day < left];
  }

  /// Soft deletes the night. A failure keeps the night and leaves the sheet
  /// open with its message.
  Future<bool> delete() async {
    final id = sleepId;
    if (id == null || deleting.value) return false;
    final seq = ++_deleteSeq;
    deleting.value = true;
    deleteFailed.value = false;
    deleteError.value = null;
    try {
      await _sleep.deleteSession(id);
      if (seq != _deleteSeq) return false;
      final changed = dayKey;
      if (changed != null) _sleep.markChanged(changed);

      // The night leaves totals and scores, so a read in flight must not put
      // the old card back.
      _nightSeq++;
      nightStatus.value = LoadStatus.ready;
      summary.value = null;
      nightDeleted.value = true;
      restored.value = false;
      return true;
    } on ApiException catch (error) {
      if (seq != _deleteSeq) return false;
      deleteFailed.value = true;
      deleteError.value = error;
      AppLogger.instance.log(
        'Sleep delete failed',
        tag: 'sleep_edit',
        error: error,
      );
      return false;
    } catch (error) {
      if (seq != _deleteSeq) return false;
      deleteFailed.value = true;
      AppLogger.instance.log(
        'Sleep delete failed',
        tag: 'sleep_edit',
        error: error,
      );
      return false;
    } finally {
      if (seq == _deleteSeq) deleting.value = false;
    }
  }

  /// Puts the night back after the toast's undo, and reads its card again.
  Future<bool> undo() async {
    final id = sleepId;
    if (id == null || restoring.value) return false;
    final ok = await _restoreSession(id, changedDay: dayKey);
    if (!ok) return false;
    nightDeleted.value = false;
    restored.value = false;
    await _readNight(keepOnFailure: true);
    return true;
  }

  /// Opens the restore sheet on [item]. A restore in flight keeps its own
  /// target, so another selection cannot replace it.
  void openRestore(DeletedSleep item) {
    if (restoring.value) return;
    selected.value = item;
    restored.value = false;
    restoreFailed.value = false;
    restoreError.value = null;
  }

  /// Closes the restore sheet; a restore in flight keeps it open.
  void closeRestore() {
    if (restoring.value) return;
    selected.value = null;
  }

  /// Puts the selected session back and reads the list again.
  Future<bool> restore() async {
    final item = selected.value;
    if (item == null || restoring.value) return false;
    final ok = await _restoreSession(item.id, changedDay: item.dayKey);
    if (!ok) return false;
    selected.value = null;
    lastRestored.value = item;
    restored.value = true;
    _dropFromList(item);
    await _readList(keepOnFailure: true);
    return true;
  }

  /// Takes a restored session out of the list right away, so a failed reread
  /// cannot show it as still deleted.
  void _dropFromList(DeletedSleep item) {
    final list = deleted.value;
    if (list == null) return;
    deleted.value = DeletedSleepList(
      count: list.count > 0 ? list.count - 1 : 0,
      items: [
        for (final row in list.items)
          if (row.id != item.id) row,
      ],
    );
  }

  /// Sends one restore of [id] and reports whether it landed. The change
  /// signal carries the restored session's own day.
  Future<bool> _restoreSession(String id, {String? changedDay}) async {
    final seq = ++_restoreSeq;
    restoring.value = true;
    restoreFailed.value = false;
    restoreError.value = null;
    try {
      await _sleep.restoreSession(id);
      if (seq != _restoreSeq) return false;
      if (changedDay != null) _sleep.markChanged(changedDay);
      return true;
    } on ApiException catch (error) {
      if (seq != _restoreSeq) return false;
      restoreFailed.value = true;
      restoreError.value = error;
      AppLogger.instance.log(
        'Sleep restore failed',
        tag: 'sleep_edit',
        error: error,
      );
      return false;
    } catch (error) {
      if (seq != _restoreSeq) return false;
      restoreFailed.value = true;
      AppLogger.instance.log(
        'Sleep restore failed',
        tag: 'sleep_edit',
        error: error,
      );
      return false;
    } finally {
      if (seq == _restoreSeq) restoring.value = false;
    }
  }

  /// Reads the night's card from the Night page's source.
  Future<void> _readNight({bool keepOnFailure = false}) async {
    final key = dayKey;
    if (key == null) return;
    final seq = ++_nightSeq;
    if (!keepOnFailure) nightStatus.value = LoadStatus.loading;
    try {
      final night = await _trends.sleepDay(key);
      if (seq != _nightSeq) return;
      summary.value = night;
      nightStatus.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (seq != _nightSeq) return;
      AppLogger.instance.log(
        'Delete sleep night failed',
        tag: 'sleep_edit',
        error: error,
      );
      if (keepOnFailure) return;
      nightStatus.value = LoadStatus.failed;
    } catch (error) {
      if (seq != _nightSeq) return;
      AppLogger.instance.log(
        'Delete sleep night failed',
        tag: 'sleep_edit',
        error: error,
      );
      if (keepOnFailure) return;
      nightStatus.value = LoadStatus.failed;
    }
  }

  /// Reads the sessions still restorable.
  Future<void> _readList({bool keepOnFailure = false}) async {
    final seq = ++_listSeq;
    if (!keepOnFailure) listStatus.value = LoadStatus.loading;
    try {
      final list = await _sleep.fetchDeleted();
      if (seq != _listSeq) return;
      deleted.value = list;
      listStatus.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (seq != _listSeq) return;
      AppLogger.instance.log(
        'Deleted sleep list failed',
        tag: 'sleep_edit',
        error: error,
      );
      if (keepOnFailure) return;
      listStatus.value = LoadStatus.failed;
    } catch (error) {
      if (seq != _listSeq) return;
      AppLogger.instance.log(
        'Deleted sleep list failed',
        tag: 'sleep_edit',
        error: error,
      );
      if (keepOnFailure) return;
      listStatus.value = LoadStatus.failed;
    }
  }
}
