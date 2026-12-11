import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/sleep_thresholds.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';

/// The Profile extras states Pen draws.
enum ProfileExtrasState { loading, failed, view, saving, saved, saveFailed }

/// What the last save reported.
enum ProfileExtrasSaveStatus { idle, saving, saved, failed }

/// Which word the hero draws.
enum ProfileExtrasHero { paused, level, notSet }

/// You & settings › Profile extras: the usual activity, the beta blocker and
/// pregnant flags, the sleep need and the save back to the profile.
///
/// The state priority is: the save report (saved, save failed, saving), then
/// the load (loading, failed), then the view. A dirty draft is the edited
/// state; Pen draws the same frame for a clean and an edited draft.
class ProfileExtrasController extends GetxController {
  ProfileExtrasController({required ProfileService profile})
    : _profile = profile;

  /// The activity levels the dots offer, in frame order.
  static const List<String> activityLevelOptions = [
    'none',
    'light',
    'low',
    'mid',
    'high',
  ];

  /// The sleep need range Pen draws: 7 h to 9 h.
  static const int needMinMinutes = 420;
  static const int needMaxMinutes = 540;

  /// One tap of the minus or plus button.
  static const int needStepMinutes = 30;

  final ProfileService _profile;

  final Rx<LoadStatus> loadStatus = LoadStatus.loading.obs;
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

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the profile into the draft.
  Future<void> load() async {
    loadStatus.value = LoadStatus.loading;
    saveStatus.value = ProfileExtrasSaveStatus.idle;
    try {
      final details = await _profile.fetchProfile();
      _accept(details);
      loadStatus.value = LoadStatus.ready;
    } on ApiException catch (error) {
      loadStatus.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
      AppLogger.instance.log(
        'Profile extras load failed',
        tag: 'profile',
        error: error,
      );
    } catch (error) {
      loadStatus.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Profile extras load failed',
        tag: 'profile',
        error: error,
      );
    }
  }

  /// The state Pen names, in priority order: the save report, then the load,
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
      case LoadStatus.notConfigured:
        return ProfileExtrasState.failed;
      case LoadStatus.ready:
        break;
    }
    return ProfileExtrasState.view;
  }

  /// The hero's word: a pregnancy pauses the VO2 max estimate, so it wins
  /// over the activity level. Without a level the hero draws its unset word.
  ProfileExtrasHero get hero {
    if (pregnant.value) return ProfileExtrasHero.paused;
    return activityLevel.value == null
        ? ProfileExtrasHero.notSet
        : ProfileExtrasHero.level;
  }

  /// The sleep need the screen shows, in minutes: the draft, or the age
  /// default while the draft leaves it unset.
  int get needMin => sleepNeedMin.value ?? sleepNeedMinutes;

  /// Whether the sleep need follows the age default.
  bool get needIsDefault => sleepNeedMin.value == null;

  /// Where the need sits on the 7 h to 9 h track, from 0 to 1.
  double get needFraction =>
      ((needMin - needMinMinutes) / (needMaxMinutes - needMinMinutes)).clamp(
        0.0,
        1.0,
      );

  /// Whether the draft differs from the loaded profile. Before a profile
  /// loads, an empty profile is the baseline.
  bool get isDirty {
    final details = _loaded.value;
    return activityLevel.value != _level(details?.activityLevel) ||
        onBetaBlockers.value != (details?.onBetaBlockers ?? false) ||
        pregnant.value != (details?.pregnant ?? false) ||
        sleepNeedMin.value != details?.sleepNeedMin;
  }

  bool get saving => saveStatus.value == ProfileExtrasSaveStatus.saving;

  /// Save is offered for a loaded profile, only while the draft is dirty and
  /// never twice at once.
  bool get canSave =>
      loadStatus.value == LoadStatus.ready && isDirty && !saving;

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

  /// Sends the draft. A success makes the draft the loaded profile; a failure
  /// keeps the draft for [retry].
  Future<void> save() async {
    if (!canSave) return;
    saveStatus.value = ProfileExtrasSaveStatus.saving;
    try {
      await _profile.submitProfileExtras(
        activityLevel: activityLevel.value,
        onBetaBlockers: onBetaBlockers.value,
        pregnant: pregnant.value,
        sleepNeedMin: sleepNeedMin.value,
      );
      _acceptDraft();
      saveStatus.value = ProfileExtrasSaveStatus.saved;
    } catch (error) {
      AppLogger.instance.log(
        'Profile extras save failed',
        tag: 'profile',
        error: error,
      );
      saveStatus.value = ProfileExtrasSaveStatus.failed;
    }
  }

  /// Re-sends the kept draft after a failed save.
  Future<void> retry() async {
    if (saveStatus.value != ProfileExtrasSaveStatus.failed) return;
    await save();
  }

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

  /// Copies the served extras into the draft.
  void _accept(UserProfileDetails details) {
    _loaded.value = details;
    activityLevel.value = _level(details.activityLevel);
    onBetaBlockers.value = details.onBetaBlockers ?? false;
    pregnant.value = details.pregnant ?? false;
    sleepNeedMin.value = details.sleepNeedMin;
  }

  /// Makes the saved draft the new baseline, so the next edit alone asks for
  /// another save.
  void _acceptDraft() {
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
      activityLevel: activityLevel.value,
      onBetaBlockers: onBetaBlockers.value,
      pregnant: pregnant.value,
      sleepNeedMin: sleepNeedMin.value,
      sleepNeedSource: current?.sleepNeedSource,
    );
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
