import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/modules/hr_zones/views/hr_zones_copy.dart';

/// The Heart zones states OpenPencil draws, in priority order.
enum HrZonesPageState {
  /// The five zones, the maximum hero and the note.
  fiveZones,

  /// A zone's edge sheet is open, editing its two starts and ends.
  editingEdge,

  /// The reset confirm dialog sits over a custom page.
  resetConfirm,

  /// A save just landed; the saved toast shows.
  saved,

  /// The max heart rate sheet is open.
  setMax,

  /// A save is in flight; the open sheet keeps its draft.
  saving,

  /// A save failed; the open sheet keeps its draft and shows the message.
  saveFailed,

  /// The profile is being read for the first time.
  loading,

  /// The profile could not be read at all.
  loadError,
}

/// Heart zones: the maximum heart rate, its source, and the five zone edges
/// that can be moved and saved through [HrZonesService].
///
/// The page state priority is: loading, load error, saving, save failed,
/// reset confirm, saved, set max, editing edge, five zones. Overlays keep
/// their draft on a failed save so the owner can retry.
class HrZonesController extends GetxController {
  HrZonesController({required HrZonesService hrZones}) : _hrZones = hrZones;

  final HrZonesService _hrZones;

  /// The profile the page draws; null until the read lands.
  final Rxn<HrZoneProfile> profile = Rxn<HrZoneProfile>();

  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// True while the max heart rate sheet is open.
  final RxBool maxSheetOpen = false.obs;

  /// The one-based zone whose edge sheet is open; null when closed.
  final RxnInt editingZone = RxnInt();

  /// The draft zone starts, whole percents of the maximum as the server stores
  /// them, while the edge sheet edits them.
  final RxList<int> draftStartsPct = <int>[].obs;

  /// The draft maximum in the max sheet.
  final RxInt maxDraft = defaultMaxHrFallback.obs;

  /// True while the reset confirm dialog is open.
  final RxBool resetConfirmOpen = false.obs;

  final RxBool saving = false.obs;

  /// True while [learnAgain] is being sent.
  final RxBool learning = false.obs;

  /// True when the last save failed; the draft stays for a retry.
  final RxBool saveFailed = false.obs;

  /// True after a save lands, until the toast is dismissed or a new action.
  final RxBool saved = false.obs;

  /// The server error of the last failed save, when there was one.
  final Rxn<ApiException> saveError = Rxn<ApiException>();

  int _generation = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the profile through the one provider. A failure shows Try again.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    editingZone.value = null;
    maxSheetOpen.value = false;
    resetConfirmOpen.value = false;
    draftStartsPct.clear();
    saving.value = false;
    saveFailed.value = false;
    saved.value = false;
    saveError.value = null;
    try {
      final resolved = await _hrZones.resolve();
      if (generation != _generation) return;
      profile.value = resolved;
      status.value = LoadStatus.ready;
    } catch (error) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Heart zones read failed',
        tag: 'hr_zones',
        error: error,
      );
    }
  }

  /// The state OpenPencil draws.
  HrZonesPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return HrZonesPageState.loading;
      case LoadStatus.failed:
        return HrZonesPageState.loadError;
      case LoadStatus.ready:
        break;
    }
    if (saving.value) return HrZonesPageState.saving;
    if (saveFailed.value) return HrZonesPageState.saveFailed;
    if (resetConfirmOpen.value) return HrZonesPageState.resetConfirm;
    if (saved.value) return HrZonesPageState.saved;
    if (maxSheetOpen.value) return HrZonesPageState.setMax;
    if (editingZone.value != null) return HrZonesPageState.editingEdge;
    return HrZonesPageState.fiveZones;
  }

  /// The zone calculator for the loaded profile.
  HrZoneModel? get model => profile.value?.model;

  /// The loaded profile's zone starts; the usual zones before the read.
  List<double> get startsPct =>
      profile.value?.zoneStartsPct ?? defaultZoneStartsPct;

  /// True when the stored starts are not the usual 50 to 90 zones.
  bool get customZones =>
      profile.value != null &&
      !isDefaultZoneStarts(profile.value!.zoneStartsPct);

  /// The message the failed-save banner shows: the server's own message
  /// when it sent one.
  String get saveErrorMessage {
    final message = saveError.value?.message;
    return message != null && message.trim().isNotEmpty
        ? message
        : HrZonesCopy.saveFailedSub;
  }

  /// Opens the edge sheet of [zone], starting from the saved edges.
  void openEdgeSheet(int zone) {
    final loaded = profile.value;
    if (loaded == null || saving.value || zone < 1 || zone > 5) return;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    maxSheetOpen.value = false;
    resetConfirmOpen.value = false;
    draftStartsPct.assignAll([
      for (final pct in loaded.zoneStartsPct) pct.round(),
    ]);
    editingZone.value = zone;
  }

  /// Closes the edge sheet without saving the draft.
  void closeEdgeSheet() {
    if (saving.value) return;
    editingZone.value = null;
    draftStartsPct.clear();
    saveFailed.value = false;
    saveError.value = null;
  }

  /// Opens the max heart rate sheet on the loaded maximum.
  void openMaxSheet() {
    final loaded = profile.value;
    if (loaded == null || saving.value) return;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    editingZone.value = null;
    resetConfirmOpen.value = false;
    maxDraft.value = loaded.maxHr.clamp(minManualMaxHr, maxManualMaxHr);
    maxSheetOpen.value = true;
  }

  /// Closes the max heart rate sheet without saving.
  void closeMaxSheet() {
    if (saving.value) return;
    maxSheetOpen.value = false;
    saveFailed.value = false;
    saveError.value = null;
  }

  /// Opens the reset confirm dialog over a custom page.
  void openResetConfirm() {
    if (profile.value == null || saving.value || !customZones) return;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    resetConfirmOpen.value = true;
  }

  /// Closes the reset confirm dialog, keeping the custom edges.
  void cancelResetConfirm() {
    if (saving.value) return;
    resetConfirmOpen.value = false;
    saveFailed.value = false;
    saveError.value = null;
  }

  /// Hides the saved toast.
  void dismissSaved() => saved.value = false;

  /// The bpm the draft's zone at [index] starts at.
  int _startBpm(int index, int maxHr) =>
      zoneStartBpmForPct(draftStartsPct[index].toDouble(), maxHr);

  /// The draft value of the edited zone's start edge.
  int? get draftStartBpm {
    final zone = editingZone.value;
    final loaded = profile.value;
    if (zone == null || loaded == null || draftStartsPct.length < 5) return null;
    return _startBpm(zone - 1, loaded.maxHr);
  }

  /// The draft value of the edited zone's end edge; null for zone 5.
  int? get draftEndBpm {
    final zone = editingZone.value;
    final loaded = profile.value;
    if (zone == null || loaded == null || zone >= 5) return null;
    if (draftStartsPct.length < 5) return null;
    return _startBpm(zone, loaded.maxHr) - 1;
  }

  int? get draftMaxBpm => maxSheetOpen.value ? maxDraft.value : null;

  /// True when the start at [index] may move one percent: whole percents from
  /// 30 to 99, neighbours at least 2 bpm apart, the last below the maximum.
  bool _canMoveBoundary(int index, int direction, int maxHr) {
    if (draftStartsPct.length < 5) return false;
    final pct = draftStartsPct[index] + direction;
    if (pct < 30 || pct > 99) return false;
    final next = zoneStartBpmForPct(pct.toDouble(), maxHr);
    if (index > 0 && next < _startBpm(index - 1, maxHr) + 2) return false;
    return index == 4
        ? next < maxHr
        : next <= _startBpm(index + 1, maxHr) - 2;
  }

  /// True when the Starts at minus or plus moves the edited start.
  bool canStepStartsAt(int direction) {
    final loaded = profile.value;
    final zone = editingZone.value;
    if (loaded == null || zone == null || saving.value) return false;
    return _canMoveBoundary(zone - 1, direction, loaded.maxHr);
  }

  /// Steps the edited zone's start edge by [direction] percent of the maximum.
  void stepStartsAt(int direction) {
    final loaded = profile.value;
    final zone = editingZone.value;
    if (loaded == null || zone == null || saving.value) return;
    final index = zone - 1;
    if (!_canMoveBoundary(index, direction, loaded.maxHr)) return;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    draftStartsPct[index] = draftStartsPct[index] + direction;
  }

  /// True when the Ends at minus or plus moves the edited end edge.
  bool canStepEndsAt(int direction) {
    final loaded = profile.value;
    final zone = editingZone.value;
    if (loaded == null || zone == null || zone >= 5 || saving.value) {
      return false;
    }
    return _canMoveBoundary(zone, direction, loaded.maxHr);
  }

  /// Steps the edited zone's end edge by [direction] percent of the maximum.
  void stepEndsAt(int direction) {
    final loaded = profile.value;
    final zone = editingZone.value;
    if (loaded == null || zone == null || zone >= 5 || saving.value) return;
    if (!canStepEndsAt(direction)) return;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    draftStartsPct[zone] = draftStartsPct[zone] + direction;
  }

  /// Resets the sheet's draft edges to the usual 50 to 90 zones.
  void resetDraftToUsual() {
    final loaded = profile.value;
    if (loaded == null || editingZone.value == null || saving.value) return;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    draftStartsPct.assignAll([
      for (final pct in defaultZoneStartsPct) pct.round(),
    ]);
  }

  /// Steps the max sheet's draft maximum within 120 to 230 bpm.
  void stepMax(int direction) {
    if (!maxSheetOpen.value || saving.value) return;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    maxDraft.value = (maxDraft.value + direction).clamp(
      minManualMaxHr,
      maxManualMaxHr,
    );
  }

  bool get canStepMaxUp => !saving.value && maxDraft.value < maxManualMaxHr;

  bool get canStepMaxDown => !saving.value && maxDraft.value > minManualMaxHr;

  /// Saves the edge sheet's draft. The current manual maximum, when there is
  /// one, rides with the edge change so it is not cleared.
  Future<bool> saveEdgeDraft() {
    final loaded = profile.value;
    final zone = editingZone.value;
    if (loaded == null || zone == null || saving.value || draftStartsPct.length < 5) {
      return Future<bool>.value(false);
    }
    return _save(
      maxHrBpm: loaded.source == MaxHrSource.manual ? loaded.maxHr : null,
      zoneStartsPct: [for (final pct in draftStartsPct) pct.toDouble()],
      close: () {
        editingZone.value = null;
        draftStartsPct.clear();
      },
    );
  }

  /// Saves the max sheet's maximum with the current zone starts.
  Future<bool> saveMaxDraft() {
    final loaded = profile.value;
    if (loaded == null || !maxSheetOpen.value || saving.value) {
      return Future<bool>.value(false);
    }
    final starts = isDefaultZoneStarts(loaded.zoneStartsPct)
        ? null
        : [for (final pct in loaded.zoneStartsPct) pct.toDouble()];
    return _save(
      maxHrBpm: maxDraft.value.clamp(minManualMaxHr, maxManualMaxHr),
      zoneStartsPct: starts,
      close: () => maxSheetOpen.value = false,
    );
  }

  /// Sends the failed save's draft again.
  Future<bool> retrySave() {
    if (editingZone.value != null) return saveEdgeDraft();
    if (maxSheetOpen.value) return saveMaxDraft();
    return confirmReset();
  }

  /// Clears the manual maximum and asks the server to learn it again,
  /// keeping any custom zone edges.
  Future<bool> learnAgain() async {
    final loaded = profile.value;
    if (loaded == null || saving.value) return false;
    final starts = isDefaultZoneStarts(loaded.zoneStartsPct)
        ? null
        : [for (final pct in loaded.zoneStartsPct) pct.toDouble()];
    learning.value = true;
    try {
      return await _save(maxHrBpm: null, zoneStartsPct: starts, close: () {});
    } finally {
      learning.value = false;
    }
  }

  /// Sends the usual 50 to 90 zones and closes the confirm dialog when they
  /// land. The manual maximum, when there is one, rides along.
  Future<bool> confirmReset() {
    final loaded = profile.value;
    if (loaded == null || saving.value) return Future<bool>.value(false);
    return _save(
      maxHrBpm: loaded.source == MaxHrSource.manual ? loaded.maxHr : null,
      zoneStartsPct: null,
      close: () => resetConfirmOpen.value = false,
    );
  }

  Future<bool> _save({
    required int? maxHrBpm,
    required List<double>? zoneStartsPct,
    required VoidCallback close,
  }) async {
    if (saving.value) return false;
    saving.value = true;
    saveFailed.value = false;
    saveError.value = null;
    saved.value = false;
    try {
      final updated = await _hrZones.save(
        maxHrBpm: maxHrBpm,
        zoneStartsPct: zoneStartsPct,
      );
      profile.value = updated;
      close();
      saved.value = true;
      return true;
    } on ApiException catch (error) {
      saveError.value = error;
      saveFailed.value = true;
      return false;
    } catch (error) {
      AppLogger.instance.log(
        'Heart zones save failed',
        tag: 'hr_zones',
        error: error,
      );
      saveError.value = null;
      saveFailed.value = true;
      return false;
    } finally {
      saving.value = false;
    }
  }
}
