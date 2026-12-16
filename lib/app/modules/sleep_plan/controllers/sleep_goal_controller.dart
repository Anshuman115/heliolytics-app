import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/age.dart';
import 'package:heliolytics/app/data/models/goals.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/goals_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';

/// The Sleep goal sheet states OpenPencil draws, in priority order: the goals read
/// that failed, a save in flight, a save that failed, a save that just
/// landed, the need-from-age view, the saved copy, and the wheels.
///
/// The read before the first frame is the separate `loading` getter, since
/// OpenPencil draws no frame for it.
enum SleepGoalState {
  /// The goals read failed, or the phone cannot reach the server and holds no
  /// saved copy: only the card with Try again.
  loadFailed,
  saving,
  saveFailed,
  saved,
  needFromAge,

  /// The phone shows its saved copy; Save waits.
  offline,
  wheels,
}

/// Sleep › Sleep goal: the Goals sleep target the wheel edits, the need it
/// sits over, and the age the need falls back to.
///
/// The goal is the Goals `sleepMin` target, the same value the Goals sheet
/// edits. The need is read only here. A save reads the goals again and sends
/// every target with this goal changed, so the other goals stay as stored.
class SleepGoalController extends GetxController {
  SleepGoalController({
    required GoalsService goals,
    required ProfileService profile,
    required ConnectivityState connectivity,
    String Function()? today,
  }) : _goals = goals,
       _profile = profile,
       _connectivity = connectivity,
       _today = today ?? todayDayKey;

  /// The goal this sheet edits.
  static const GoalKind goalKind = GoalKind.sleepMin;

  final GoalsService _goals;
  final ProfileService _profile;
  final ConnectivityState _connectivity;
  final String Function() _today;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// True when the loaded goals are the saved copy, because the phone could
  /// not reach the server. Taken once the read that filled them is done.
  final RxBool offline = false.obs;
  final Rxn<Goals> goals = Rxn<Goals>();
  final Rxn<UserProfileDetails> profile = Rxn<UserProfileDetails>();

  /// The goal the wheel shows, before the first move.
  final RxnInt draftMin = RxnInt();

  final RxBool needFromAgeOpen = false.obs;
  final RxBool saving = false.obs;
  final RxBool saved = false.obs;
  final RxBool saveFailed = false.obs;
  final Rxn<ApiException> saveError = Rxn<ApiException>();

  bool _goalsFailed = false;

  /// True when the profile read answered with the phone profile, which holds
  /// no sleep need: the sheet has no saved copy of its own fields.
  bool _phoneProfile = false;
  int _loadGeneration = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// True while the goals and profile read is in flight.
  bool get loading => status.value == LoadStatus.loading;

  /// The sheet state OpenPencil names.
  SleepGoalState get state {
    if (status.value == LoadStatus.failed ||
        status.value == LoadStatus.notConfigured) {
      return SleepGoalState.loadFailed;
    }
    if (saving.value) return SleepGoalState.saving;
    if (saveFailed.value) return SleepGoalState.saveFailed;
    if (saved.value) return SleepGoalState.saved;
    if (needFromAgeOpen.value) return SleepGoalState.needFromAge;
    if (offline.value) return SleepGoalState.offline;
    return SleepGoalState.wheels;
  }

  /// The goal's range from the Goals limits; null before the read lands.
  GoalLimit? get limit => goals.value?.limit(goalKind);

  int? get minMin => limit?.min;

  int? get maxMin => limit?.max;

  int? get stepMin => limit?.step;

  /// The stored goal; null when the person has not set one.
  int? get goalMin => goals.value?.sleepMin;

  /// The value the wheels show: the draft, else the stored goal, else the
  /// need while it sits in range, else the range's lowest stop.
  int? get wheelMin {
    final draft = draftMin.value;
    if (draft != null) return draft;
    final goal = goalMin;
    if (goal != null) return goal;
    final need = needMin;
    final range = limit;
    if (need != null && (range == null || range.allows(need))) return need;
    return range?.min;
  }

  /// The body's need, read only here.
  int? get needMin => profile.value?.sleepNeedMin;

  /// Where the need came from: `profile`, `age` or `default`.
  String? get needSource => profile.value?.sleepNeedSource;

  /// The age the profile's birth date gives today.
  int? get ageYears {
    final birth = profile.value?.birthDate;
    return birth == null ? null : ageYearsOn(birth, _today());
  }

  /// The age guideline beside the age on the need-from-age view.
  int? get ageRangeMin => profile.value?.sleepNeedAgeRangeMin;

  int? get ageRangeMax => profile.value?.sleepNeedAgeRangeMax;

  /// The goal minus the need; null when either is missing.
  int? get overNeedMin {
    final draft = draftMin.value;
    final need = needMin;
    if (draft == null || need == null) return null;
    return draft - need;
  }

  /// True when the draft sits inside the goal's range.
  bool get inRange {
    final draft = draftMin.value;
    final range = limit;
    if (draft == null || range == null) return false;
    return range.allows(draft);
  }

  /// True when the four goals beside the sleep goal are stored, so a save can
  /// send a full set.
  bool get otherGoalsSet {
    final stored = goals.value;
    if (stored == null) return false;
    return stored.steps != null &&
        stored.activeHours != null &&
        stored.workoutsPerWeek != null &&
        stored.activeKcal != null;
  }

  /// True when Save may send the draft: the read landed and is not the saved
  /// copy, the other goals are stored, and the draft is inside the range.
  bool get canSave =>
      status.value == LoadStatus.ready &&
      !offline.value &&
      !saving.value &&
      otherGoalsSet &&
      inRange;

  /// Reads the goals and the profile in parallel. The goals read decides the
  /// sheet; a profile failure leaves the need out and keeps the sheet usable.
  /// A newer read that starts first keeps the sheet, so an older reply cannot
  /// replace it.
  Future<void> load() async {
    final generation = ++_loadGeneration;
    status.value = LoadStatus.loading;
    offline.value = false;
    needFromAgeOpen.value = false;
    _clearSaveReport();
    _goalsFailed = false;
    _phoneProfile = false;
    await Future.wait([_readGoals(generation), _readProfile(generation)]);
    if (generation != _loadGeneration) return;
    if (_goalsFailed || _phoneProfile) {
      status.value = LoadStatus.failed;
      return;
    }
    offline.value = _connectivity.offline.value;
    status.value = LoadStatus.ready;
    draftMin.value = goalMin ?? _needInRange ?? limit?.min;
  }

  /// Sets the wheel to [minutes].
  void setDraft(int minutes) {
    draftMin.value = minutes;
    _clearSaveReport();
  }

  /// Moves the wheel by [direction] steps, held inside the range.
  void step(int direction) {
    final range = limit;
    if (range == null) return;
    final current = wheelMin ?? range.min;
    draftMin.value = (current + direction * range.step).clamp(
      range.min,
      range.max,
    );
    _clearSaveReport();
  }

  void openNeedFromAge() {
    needFromAgeOpen.value = true;
    _clearSaveReport();
  }

  void closeNeedFromAge() => needFromAgeOpen.value = false;

  /// Stores the goal by changing only [GoalKind.sleepMin] on the goals as they
  /// are stored now, and answers the saved minutes so the plan page can reload
  /// and report them.
  ///
  /// A second save while one is in flight is ignored. A failure keeps the
  /// draft, so Save works as Try again with the same intended minutes.
  Future<int?> save() async {
    if (saving.value) return null;
    final draft = draftMin.value;
    final range = limit;
    if (!canSave || draft == null || range == null || !range.allows(draft)) {
      return null;
    }
    saving.value = true;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    try {
      final targets = await _goals.update({goalKind: draft});
      final current = goals.value;
      if (current != null) {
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
      draftMin.value = draft;
      saved.value = true;
      return draft;
    } on ApiException catch (error) {
      saveFailed.value = true;
      saveError.value = error;
      AppLogger.instance.log(
        'Sleep goal save failed',
        tag: 'sleep_plan',
        error: error,
      );
      return null;
    } catch (error) {
      saveFailed.value = true;
      AppLogger.instance.log(
        'Sleep goal save failed',
        tag: 'sleep_plan',
        error: error,
      );
      return null;
    } finally {
      saving.value = false;
    }
  }

  /// Reads the goals again after a failed read, or sends the draft again
  /// after a failed save.
  Future<int?> retry() async {
    if (status.value != LoadStatus.ready) {
      await load();
      return null;
    }
    return save();
  }

  int? get _needInRange {
    final need = needMin;
    final range = limit;
    if (need == null) return null;
    return range == null || range.allows(need) ? need : null;
  }

  void _clearSaveReport() {
    if (saving.value) return;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
  }

  Future<void> _readGoals(int generation) async {
    try {
      final fresh = await _goals.fetch();
      if (generation != _loadGeneration) return;
      goals.value = fresh;
    } on ApiException catch (error) {
      if (generation != _loadGeneration) return;
      _goalsFailed = true;
      AppLogger.instance.log(
        'Sleep goal read failed',
        tag: 'sleep_plan',
        error: error,
      );
    } catch (error) {
      if (generation != _loadGeneration) return;
      _goalsFailed = true;
      AppLogger.instance.log(
        'Sleep goal read failed',
        tag: 'sleep_plan',
        error: error,
      );
    }
  }

  Future<void> _readProfile(int generation) async {
    try {
      final fresh = await _profile.fetchProfile();
      if (generation != _loadGeneration) return;
      if (_profile.showingPhoneCopy.value) {
        _phoneProfile = true;
        return;
      }
      profile.value = fresh;
    } catch (error) {
      AppLogger.instance.log(
        'Sleep goal profile failed',
        tag: 'sleep_plan',
        error: error,
      );
    }
  }
}
