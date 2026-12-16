import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/goals.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/goals_service.dart';

/// The Goals sheet states OpenPencil draws, in priority order.
enum GoalsPageState {
  loading,

  /// The read failed, or the phone cannot reach the server and holds no saved
  /// copy: only the card with Try again.
  failed,

  /// The phone shows its saved copy: the rows stay, the steppers and Save
  /// wait.
  offline,

  /// A typed value sits outside its goal's range.
  outOfRange,

  /// A save is in flight.
  saving,

  /// A save did not land; the draft keeps the values to retry.
  saveFailed,

  /// A save just landed.
  saved,

  /// One goal's slider is open.
  editing,

  /// No goal is stored yet; every row shows its 30-day suggestion.
  noneSet,

  /// Every goal is stored.
  set,
}

/// Goals: the five goals, their ranges and the 30-day suggestions, with the
/// draft the sheet edits and the save it sends.
///
/// The page state priority is: loading, failed, offline, out of range,
/// saving, save failed, saved, editing, none set, set.
class GoalsController extends GetxController {
  GoalsController({
    required GoalsService goals,
    required ConnectivityState connectivity,
  }) : _goals = goals,
       _connectivity = connectivity;

  final GoalsService _goals;
  final ConnectivityState _connectivity;

  /// True when the shown goals are the saved copy, because the phone could
  /// not reach the server. Taken from the read that filled them.
  final RxBool offline = false.obs;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<Goals> goals = Rxn<Goals>();

  /// The values changed since the read, by goal.
  final RxMap<GoalKind, int> draft = <GoalKind, int>{}.obs;

  /// The goal whose slider is open.
  final Rx<GoalKind?> editing = Rxn<GoalKind>();

  /// The goal whose typed value is outside its range.
  final Rx<GoalKind?> outOfRange = Rxn<GoalKind>();

  int _loadGeneration = 0;

  final RxBool saving = false.obs;
  final RxBool saved = false.obs;
  final RxBool saveFailed = false.obs;
  final Rxn<ApiException> saveError = Rxn<ApiException>();

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the goals; a failure keeps nothing and offers Try again.
  Future<void> load() async {
    final generation = ++_loadGeneration;
    status.value = LoadStatus.loading;
    offline.value = false;
    _clearSaveReport();
    try {
      final read = await _goals.fetch();
      if (generation != _loadGeneration) return;
      goals.value = read;
      draft.clear();
      outOfRange.value = null;
      offline.value = _connectivity.offline.value;
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (generation != _loadGeneration) return;
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
      AppLogger.instance.log('Goals failed', tag: 'goals', error: error);
    } catch (error) {
      if (generation != _loadGeneration) return;
      status.value = LoadStatus.failed;
      AppLogger.instance.log('Goals failed', tag: 'goals', error: error);
    }
  }

  /// The sheet state OpenPencil names.
  GoalsPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return GoalsPageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return GoalsPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (offline.value) return GoalsPageState.offline;
    if (outOfRange.value != null) return GoalsPageState.outOfRange;
    if (saving.value) return GoalsPageState.saving;
    if (saveFailed.value) return GoalsPageState.saveFailed;
    if (saved.value) return GoalsPageState.saved;
    if (editing.value != null) return GoalsPageState.editing;
    if (!anySet) return GoalsPageState.noneSet;
    return GoalsPageState.set;
  }

  /// The goal's range; null before the read lands.
  GoalLimit? limit(GoalKind kind) => goals.value?.limit(kind);

  /// The value the sheet shows: the draft when it holds one, else the stored
  /// goal.
  int? value(GoalKind kind) => draft[kind] ?? goals.value?.value(kind);

  /// The 30-day suggestion for [kind], or null when there is none.
  int? suggestion(GoalKind kind) => goals.value?.suggestion(kind);

  /// True when a suggestion exists and differs from the value shown.
  bool canUseSuggestion(GoalKind kind) {
    final suggested = suggestion(kind);
    return suggested != null && suggested != value(kind);
  }

  /// True when any row offers a suggestion to take.
  bool get canUseSuggestions => GoalKind.values.any(canUseSuggestion);

  /// True when at least one goal is stored.
  bool get anySet => GoalKind.values.any((kind) => value(kind) != null);

  /// The number a row shows: its value, else its suggestion.
  int? shown(GoalKind kind) => value(kind) ?? suggestion(kind);

  /// The goals with neither a value nor a suggestion. The server stores all
  /// five goals at once, so Save waits until the person sets these.
  List<GoalKind> get unset => [
    for (final kind in GoalKind.values)
      if (shown(kind) == null) kind,
  ];

  /// True when every shown value sits inside its range.
  bool get inRange => GoalKind.values.every((kind) {
    final value = this.value(kind);
    final limit = this.limit(kind);
    return value == null || limit == null || limit.allows(value);
  });

  /// True while the goals can be changed: read, and not the saved copy.
  bool get editable => status.value == LoadStatus.ready && !offline.value;

  /// True when Save may send the draft. The server stores all five goals at
  /// once, so every row needs a number; a shown suggestion counts and is
  /// saved with the rest.
  bool get canSave => editable && !saving.value && unset.isEmpty && inRange;

  /// The slider's step for [kind]; one before the read lands.
  int stepOf(GoalKind kind) => limit(kind)?.step ?? 1;

  int? minOf(GoalKind kind) => limit(kind)?.min;

  int? maxOf(GoalKind kind) => limit(kind)?.max;

  /// True when the value reported out of range is above its maximum.
  bool get outOfRangeOverMax {
    final kind = outOfRange.value;
    if (kind == null) return false;
    final limit = this.limit(kind);
    final value = draft[kind];
    return limit != null && value != null && value > limit.max;
  }

  /// Opens one goal's slider on its current value.
  void openEditor(GoalKind kind) {
    if (!editable) return;
    editing.value = kind;
    outOfRange.value = null;
    _clearSaveReport();
  }

  /// Closes the open slider. A row reporting an out of range value stays open
  /// so the report keeps its place.
  bool closeEditor() {
    if (outOfRange.value != null) return false;
    editing.value = null;
    return true;
  }

  /// Takes a typed value and reports it when it sits outside the range.
  void setValue(GoalKind kind, int value) {
    if (!editable) return;
    draft[kind] = value;
    final limit = this.limit(kind);
    outOfRange.value = limit != null && !limit.allows(value) ? kind : null;
    editing.value = kind;
    _clearSaveReport();
  }

  /// Moves [kind] by [direction] steps, held inside its range. An unset goal
  /// moves from the suggestion it shows, else from the bottom of its range.
  void step(GoalKind kind, int direction) {
    final limit = this.limit(kind);
    if (limit == null || !editable) return;
    final current = value(kind) ?? suggestion(kind) ?? limit.min;
    final next = (current + direction * limit.step).clamp(limit.min, limit.max);
    draft[kind] = next;
    outOfRange.value = null;
    editing.value = kind;
    _clearSaveReport();
  }

  /// Copies the suggestion for [kind] into the draft.
  void useSuggestion(GoalKind kind) {
    final suggested = suggestion(kind);
    if (suggested == null || !editable) return;
    draft[kind] = suggested;
    outOfRange.value = null;
    _clearSaveReport();
  }

  /// The none set sheet's action: stores every row's suggestion. Rows with no
  /// suggestion keep Save waiting; the sheet names them.
  Future<bool> useThese() async {
    if (!editable) return false;
    outOfRange.value = null;
    _clearSaveReport();
    return save();
  }

  /// Sends only the goals the draft changed, on top of the goals as they are
  /// stored now. With nothing changed there is nothing to send. A 4xx keeps
  /// the draft and the server's message, so Save works as Try again.
  Future<bool> save() async {
    if (!canSave) return false;
    for (final kind in GoalKind.values) {
      if (value(kind) == null) draft[kind] = suggestion(kind)!;
    }
    final changes = _changes;
    if (changes.isEmpty) {
      saved.value = true;
      return true;
    }
    saving.value = true;
    saveFailed.value = false;
    saveError.value = null;
    try {
      final targets = await _goals.update(changes);
      _applySaved(targets);
      saved.value = true;
      return true;
    } on ApiException catch (error) {
      saveFailed.value = true;
      saveError.value = error;
      AppLogger.instance.log('Goals save failed', tag: 'goals', error: error);
      return false;
    } catch (error) {
      saveFailed.value = true;
      AppLogger.instance.log('Goals save failed', tag: 'goals', error: error);
      return false;
    } finally {
      saving.value = false;
    }
  }

  /// Sends the draft again after a failed save.
  Future<bool> retrySave() => save();

  /// The goals the draft changed from the read; an untouched draft is empty.
  Map<GoalKind, int> get _changes => {
    for (final kind in GoalKind.values)
      if (draft[kind] != null && draft[kind] != goals.value?.value(kind))
        kind: draft[kind]!,
  };

  void _applySaved(GoalTargets targets) {
    final current = goals.value;
    draft.clear();
    editing.value = null;
    outOfRange.value = null;
    if (current == null) return;
    goals.value = Goals(
      limits: current.limits,
      suggested: current.suggested,
      steps: targets.steps,
      sleepMin: targets.sleepMin,
      activeHours: targets.activeHours,
      workoutsPerWeek: targets.workoutsPerWeek,
      activeKcal: targets.activeKcal,
    );
  }

  void _clearSaveReport() {
    if (saving.value) return;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
  }
}
