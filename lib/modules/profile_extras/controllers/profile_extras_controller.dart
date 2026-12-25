import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/sleep_thresholds.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';

/// The Profile extras states OpenPencil draws.
enum ProfileExtrasState {
  loading,

  /// The read failed, or the phone cannot reach the server and holds no
  /// saved copy: only the card with Try again.
  failed,

  /// The phone shows its saved copy; Save waits.
  offline,
  view,
  saving,
  saved,
  saveFailed,
}

/// What the last save reported.
enum ProfileExtrasSaveStatus { idle, saving, saved, failed }

/// Which word the hero draws.
enum ProfileExtrasHero { paused, level, notSet }

/// The four fields one write sends, copied before the request so later edits
/// cannot change what it stores.
typedef _ExtrasDraft = ({
  String? activityLevel,
  bool onBetaBlockers,
  bool pregnant,
  int? sleepNeedMin,
});

/// You & settings › Profile extras: the usual activity, the beta blocker and
/// pregnant flags, the sleep need and the save back to the profile.
///
/// The state priority is: the save report (saved, save failed, saving), then
/// the load (loading, failed, offline), then the view. A dirty draft is the edited
/// state; OpenPencil draws the same frame for a clean and an edited draft.
class ProfileExtrasController extends GetxController {
  ProfileExtrasController({
    required ProfileService profile,
    required ConnectivityState connectivity,
    this.confirmingActivity = false,
  }) : _profile = profile,
       _connectivity = connectivity;

  /// True when the screen was opened to confirm the activity level, which a
  /// save does even when nothing changed.
  final bool confirmingActivity;

  /// The activity levels the dots offer, in frame order.
  static const List<String> activityLevelOptions = [
    'none',
    'light',
    'low',
    'mid',
    'high',
  ];

  /// The sleep need range OpenPencil draws: 7 h to 9 h.
  static const int needMinMinutes = 420;
  static const int needMaxMinutes = 540;

  /// One tap of the minus or plus button.
  static const int needStepMinutes = 30;

  final ProfileService _profile;
  final ConnectivityState _connectivity;

  final Rx<LoadStatus> loadStatus = LoadStatus.loading.obs;

  /// True when the loaded profile is the saved copy, because the phone could
  /// not reach the server. Taken from the read that filled the draft.
  final RxBool offline = false.obs;
  final Rx<ProfileExtrasSaveStatus> saveStatus =
      ProfileExtrasSaveStatus.idle.obs;

  /// The profile the draft started from, and the last saved draft.
  final Rxn<UserProfileDetails> _loaded = Rxn<UserProfileDetails>();

  /// The draft. A null activity level means no choice, and a null sleep need
  /// means the age default.
  final RxnString activityLevel = RxnString();
  final RxBool onBetaBlockers = false.obs;
  final RxBool pregnant = false.obs;
  final RxnInt sleepNeedMin = RxnInt();

  /// The need the server serves, whatever its source, for the screen to show
  /// while the draft leaves the override unset.
  int? _effectiveNeedMin;

  /// The saved override the draft compares against.
  int? _savedNeedMin;

  /// The write that failed, so Retry sends the same values again.
  _ExtrasDraft? _failedDraft;

  int _loadGeneration = 0;

  /// The error the last failed save reported, with the server's code and
  /// message; null after any other outcome.
  final Rxn<ApiException> saveError = Rxn<ApiException>();

  /// `profile` is the contract's explicit source; `age` and `default` are
  /// derived needs.
  static const Set<String> _explicitNeedSources = {'profile'};

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the profile into the draft. A newer read keeps the draft, so an
  /// older reply cannot replace it.
  Future<void> load() async {
    final generation = ++_loadGeneration;
    loadStatus.value = LoadStatus.loading;
    offline.value = false;
    saveStatus.value = ProfileExtrasSaveStatus.idle;
    _failedDraft = null;
    try {
      final details = await _profile.fetchProfile();
      if (generation != _loadGeneration) return;
      if (_profile.showingPhoneCopy.value) {
        // The phone copy holds none of the extras, so there is no saved copy
        // of these fields to show.
        loadStatus.value = LoadStatus.failed;
        AppLogger.instance.log(
          'Profile extras load failed: only the phone profile is saved',
          tag: 'profile',
        );
        return;
      }
      _accept(details);
      offline.value = _connectivity.offline.value;
      loadStatus.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (generation != _loadGeneration) return;
      loadStatus.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Profile extras load failed',
        tag: 'profile',
        error: error,
      );
    } catch (error) {
      if (generation != _loadGeneration) return;
      loadStatus.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Profile extras load failed',
        tag: 'profile',
        error: error,
      );
    }
  }

  /// The state OpenPencil names, in priority order: the save report, then the load,
  /// then the view.
  ProfileExtrasState get state {
    switch (saveStatus.value) {
      case ProfileExtrasSaveStatus.saved:
        return ProfileExtrasState.saved;
      case ProfileExtrasSaveStatus.failed:
        return ProfileExtrasState.saveFailed;
      case ProfileExtrasSaveStatus.saving:
        return ProfileExtrasState.saving;
      case ProfileExtrasSaveStatus.idle:
        break;
    }
    switch (loadStatus.value) {
      case LoadStatus.loading:
        return ProfileExtrasState.loading;
      case LoadStatus.failed:
        return ProfileExtrasState.failed;
      case LoadStatus.ready:
        break;
    }
    return offline.value ? ProfileExtrasState.offline : ProfileExtrasState.view;
  }

  /// The hero's word: a pregnancy pauses the VO2 max estimate, so it wins
  /// over the activity level. Without a level the hero draws its unset word.
  ProfileExtrasHero get hero {
    if (pregnant.value) return ProfileExtrasHero.paused;
    return activityLevel.value == null
        ? ProfileExtrasHero.notSet
        : ProfileExtrasHero.level;
  }

  /// The sleep need the screen shows, in minutes: the draft override, else
  /// the need the server serves, else the app's fallback.
  int get needMin =>
      sleepNeedMin.value ?? _effectiveNeedMin ?? sleepNeedMinutes;

  /// Whether the sleep need follows the age default.
  bool get needIsDefault => sleepNeedMin.value == null;

  /// Where the need sits on the 7 h to 9 h track, from 0 to 1.
  double get needFraction =>
      ((needMin - needMinMinutes) / (needMaxMinutes - needMinMinutes)).clamp(
        0.0,
        1.0,
      );

  /// Whether the draft differs from the last saved values. Before a profile
  /// loads, an empty profile is the baseline.
  bool get isDirty {
    final details = _loaded.value;
    return activityLevel.value != _level(details?.activityLevel) ||
        onBetaBlockers.value != (details?.onBetaBlockers ?? false) ||
        pregnant.value != (details?.pregnant ?? false) ||
        sleepNeedMin.value != _savedNeedMin;
  }

  bool get saving => saveStatus.value == ProfileExtrasSaveStatus.saving;

  /// Save is offered for a loaded profile, only while the draft is dirty or
  /// the chosen activity level waits to be confirmed, never twice at once and
  /// never while the profile is the saved copy.
  bool get canSave =>
      loadStatus.value == LoadStatus.ready &&
      !offline.value &&
      (isDirty || (confirmingActivity && activityLevel.value != null)) &&
      !saving;

  void selectActivityLevel(String value) {
    if (!activityLevelOptions.contains(value)) return;
    activityLevel.value = value;
    _clearSaveStatus();
  }

  void setBetaBlockers(bool value) {
    onBetaBlockers.value = value;
    _clearSaveStatus();
  }

  void setPregnant(bool value) {
    pregnant.value = value;
    _clearSaveStatus();
  }

  /// One step down, kept inside the 7 h to 9 h range. A need left at the age
  /// default steps from that default.
  void decreaseNeed() => _stepNeed(-needStepMinutes);

  /// One step up, kept inside the 7 h to 9 h range.
  void increaseNeed() => _stepNeed(needStepMinutes);

  /// Hands the need back to the age default.
  void useDefault() {
    sleepNeedMin.value = null;
    _clearSaveStatus();
  }

  /// Sends the values in the draft now. A success makes those values the
  /// baseline, so a field edited during the request stays dirty. A failure
  /// keeps the draft and the sent values for [retry].
  Future<void> save() async {
    if (!canSave) return;
    await _send(_draft);
  }

  /// Re-sends the values the failed write sent.
  Future<void> retry() async {
    if (saveStatus.value != ProfileExtrasSaveStatus.failed) return;
    final draft = _failedDraft;
    if (draft == null) return;
    await _send(draft);
  }

  Future<void> _send(_ExtrasDraft draft) async {
    saveStatus.value = ProfileExtrasSaveStatus.saving;
    _failedDraft = null;
    saveError.value = null;
    try {
      await _profile.submitProfileExtras(
        activityLevel: draft.activityLevel,
        onBetaBlockers: draft.onBetaBlockers,
        pregnant: draft.pregnant,
        sleepNeedMin: draft.sleepNeedMin,
      );
      _acceptDraft(draft);
      saveStatus.value = isDirty
          ? ProfileExtrasSaveStatus.idle
          : ProfileExtrasSaveStatus.saved;
    } catch (error) {
      _failedDraft = draft;
      saveError.value = error is ApiException ? error : null;
      AppLogger.instance.log(
        'Profile extras save failed',
        tag: 'profile',
        error: error,
      );
      saveStatus.value = ProfileExtrasSaveStatus.failed;
    }
  }

  _ExtrasDraft get _draft => (
    activityLevel: activityLevel.value,
    onBetaBlockers: onBetaBlockers.value,
    pregnant: pregnant.value,
    sleepNeedMin: sleepNeedMin.value,
  );

  void _stepNeed(int delta) {
    final target = needMin + delta;
    final next = target < needMinMinutes
        ? needMinMinutes
        : target > needMaxMinutes
        ? needMaxMinutes
        : target;
    sleepNeedMin.value = next;
    _clearSaveStatus();
  }

  /// Copies the served extras into the draft. Only a `profile` need is
  /// an override; an age or default need stays the server's value and sends
  /// null until the person edits it.
  void _accept(UserProfileDetails details) {
    final explicit = _explicitNeedSources.contains(details.sleepNeedSource);
    final override = explicit ? details.sleepNeedMin : null;
    _effectiveNeedMin = explicit ? null : details.sleepNeedMin;
    _savedNeedMin = override;
    _loaded.value = details;
    activityLevel.value = _level(details.activityLevel);
    onBetaBlockers.value = details.onBetaBlockers ?? false;
    pregnant.value = details.pregnant ?? false;
    sleepNeedMin.value = override;
  }

  /// Makes [draft] the new baseline, so a field edited during the request
  /// alone asks for another save.
  void _acceptDraft(_ExtrasDraft draft) {
    final current = _loaded.value;
    _loaded.value = UserProfileDetails(
      name: current?.name,
      birthDate: current?.birthDate,
      sex: current?.sex,
      heightCm: current?.heightCm,
      weightKg: current?.weightKg,
      units: current?.units,
      timeFormat: current?.timeFormat,
      weekStart: current?.weekStart,
      activityLevel: draft.activityLevel,
      onBetaBlockers: draft.onBetaBlockers,
      pregnant: draft.pregnant,
      sleepNeedMin: draft.sleepNeedMin,
      sleepNeedSource: current?.sleepNeedSource,
    );
    _savedNeedMin = draft.sleepNeedMin;
  }

  void _clearSaveStatus() {
    if (saveStatus.value != ProfileExtrasSaveStatus.saving) {
      saveStatus.value = ProfileExtrasSaveStatus.idle;
    }
  }

  /// A served level outside the five choices reads as no choice.
  static String? _level(String? value) =>
      activityLevelOptions.contains(value) ? value : null;
}
