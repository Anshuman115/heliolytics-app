import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/hr_zones.dart';
import 'package:heliolytics/app/data/models/hr_zones.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/app/modules/hr_zones/views/hr_zones_copy.dart';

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

  /// The draft zone starts in bpm while a sheet edits them.
  final RxList<int> draftStartsBpm = <int>[].obs;

  /// The draft maximum in the max sheet.
  final RxInt maxDraft = defaultMaxHrFallback.obs;

  /// True while the reset confirm dialog is open.
  final RxBool resetConfirmOpen = false.obs;

  final RxBool saving = false.obs;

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
    draftStartsBpm.clear();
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
    draftStartsBpm.assignAll([
      for (var z = 1; z <= 5; z++) loaded.model.startBpm(z),
    ]);
    editingZone.value = zone;
  }

  /// Closes the edge sheet without saving the draft.
  void closeEdgeSheet() {
    if (saving.value) return;
    editingZone.value = null;
    draftStartsBpm.clear();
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

  /// The draft value of the edited zone's start edge.
  int? get draftStartBpm {
    final zone = editingZone.value;
    if (zone == null || draftStartsBpm.length < 5) return null;
    return draftStartsBpm[zone - 1];
  }

  /// The draft value of the edited zone's end edge; null for zone 5.
  int? get draftEndBpm {
    final zone = editingZone.value;
    if (zone == null || zone >= 5 || draftStartsBpm.length < 5) return null;
    return draftStartsBpm[zone] - 1;
  }

  int? get draftMaxBpm => maxSheetOpen.value ? maxDraft.value : null;

  int _minStartBpm(int index, int maxHr) {
    if (index == 0) return zoneStartBpmForPct(30, maxHr);
    return draftStartsBpm[index - 1] + 2;
  }

  int _maxStartBpm(int index, int maxHr) {
    if (index == 4) return maxHr - 1;
    return draftStartsBpm[index + 1] - 2;
  }

  bool _canMoveBoundary(int index, int direction, int maxHr) {
    if (draftStartsBpm.length < 5) return false;
    final next = draftStartsBpm[index] + direction;
    return next >= _minStartBpm(index, maxHr) &&
        next <= _maxStartBpm(index, maxHr);
  }

  /// True when the Starts at minus or plus moves the edited start.
  bool canStepStartsAt(int direction) {
    final loaded = profile.value;
    final zone = editingZone.value;
    if (loaded == null || zone == null || saving.value) return false;
    return _canMoveBoundary(zone - 1, direction, loaded.maxHr);
  }

  /// Steps the edited zone's start edge by [direction] bpm, staying at least
  /// 2 bpm from its neighbours and inside 30 percent through max - 1.
  void stepStartsAt(int direction) {
    final loaded = profile.value;
    final zone = editingZone.value;
    if (loaded == null || zone == null || saving.value) return;
    final index = zone - 1;
    if (!_canMoveBoundary(index, direction, loaded.maxHr)) return;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    draftStartsBpm[index] = draftStartsBpm[index] + direction;
  }

  /// True when the Ends at minus or plus moves the edited end edge.
  bool canStepEndsAt(int direction) {
    final loaded = profile.value;
    final zone = editingZone.value;
    if (loaded == null || zone == null || zone >= 5 || saving.value) {
      return false;
    }
    final end = draftEndBpm;
    if (end == null) return false;
    final next = end + direction;
    return next >= draftStartsBpm[zone - 1] + 1 && next <= _maxEndBpm(zone);
  }

  int _maxEndBpm(int zone) {
    final maxHr = profile.value?.maxHr ?? defaultMaxHrFallback;
    if (zone >= 4) return maxHr - 2;
    return draftStartsBpm[zone + 1] - 3;
  }

  /// Steps the edited zone's end edge by [direction] bpm.
  void stepEndsAt(int direction) {
    final loaded = profile.value;
    final zone = editingZone.value;
    if (loaded == null || zone == null || zone >= 5 || saving.value) return;
    if (!canStepEndsAt(direction)) return;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    draftStartsBpm[zone] = (draftEndBpm! + direction) + 1;
  }

  /// Resets the sheet's draft edges to the usual 50 to 90 zones.
  void resetDraftToUsual() {
    final loaded = profile.value;
    if (loaded == null || editingZone.value == null || saving.value) return;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    final usual = HrZoneModel(maxHr: loaded.maxHr);
    draftStartsBpm.assignAll([
      for (var z = 1; z <= 5; z++) usual.startBpm(z),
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
    if (loaded == null || zone == null || saving.value || draftStartsBpm.length < 5) {
      return Future<bool>.value(false);
    }
    final pcts = zoneStartsPctForStartsBpm(
      startsBpm: draftStartsBpm.toList(),
      maxHr: loaded.maxHr,
    );
    return _save(
      maxHrBpm: loaded.source == MaxHrSource.manual ? loaded.maxHr : null,
      zoneStartsPct: [for (final pct in pcts) pct.toDouble()],
      close: () {
        editingZone.value = null;
        draftStartsBpm.clear();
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
  Future<bool> learnAgain() {
    final loaded = profile.value;
    if (loaded == null || saving.value) return Future<bool>.value(false);
    final starts = isDefaultZoneStarts(loaded.zoneStartsPct)
        ? null
        : [for (final pct in loaded.zoneStartsPct) pct.toDouble()];
    return _save(maxHrBpm: null, zoneStartsPct: starts, close: () {});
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
