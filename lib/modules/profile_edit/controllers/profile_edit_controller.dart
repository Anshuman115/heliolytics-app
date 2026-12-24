import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/profile/user_profile_storage.dart';

/// The Profile edit states OpenPencil draws, named after the frames.
enum ProfileEditState {
  filled,
  empty,
  nameTooLong,
  controlCharacters,
  badDateFormat,
  dateBefore1900,
  dateInTheFuture,
  badHeight,
  badWeight,
  saving,
  cloudSaveFailed,
  saved,

  /// The read failed, or the phone cannot reach the server and holds no
  /// saved copy: only the card with Try again.
  loadFailed,

  /// The phone cannot reach the server and shows its saved copy; Save waits.
  offline,
}

/// What the last save reported.
enum ProfileSaveStatus {
  /// Nothing saved since the last change, or the phone save failed.
  idle,

  /// The phone copy is written; the PUT is in flight.
  saving,

  /// The phone copy holds the edit; the PUT failed and Retry may re-send it.
  cloudSaveFailed,

  /// Both the phone copy and the server hold the edit.
  saved,
}

/// You & settings › Profile edit: the five profile fields, their validation
/// and the phone-then-cloud save.
class ProfileEditController extends GetxController {
  ProfileEditController({
    required ProfileService profile,
    required UserProfileStorage storage,
    required ConnectivityState connectivity,
  }) : _profileService = profile,
       _storage = storage,
       _connectivity = connectivity;

  final ProfileService _profileService;
  final UserProfileStorage _storage;
  final ConnectivityState _connectivity;

  final Rx<LoadStatus> loadStatus = LoadStatus.loading.obs;

  /// True when the loaded form is the saved copy, because the phone could not
  /// reach the server. Taken from the read that filled the form, so a later
  /// reply from another screen cannot clear it.
  final RxBool offline = false.obs;
  final Rx<ProfileSaveStatus> saveStatus = ProfileSaveStatus.idle.obs;

  /// The error the last failed cloud save reported, with the server's code
  /// and message; null after any other outcome.
  final Rxn<ApiException> saveError = Rxn<ApiException>();

  /// True when the last save could not be written on this phone.
  final RxBool phoneSaveFailed = false.obs;

  /// The fields as last read or written on this phone.
  final Rx<(String, String, String?, String, String)> _baseline = Rx((
    '',
    '',
    null,
    '',
    '',
  ));

  /// Moves on every [load], so a slow earlier read cannot write over a newer
  /// one.
  int _loadGeneration = 0;

  /// The field text exactly as the form shows it.
  final RxString name = ''.obs;
  final RxString birthDate = ''.obs;
  final RxnString sex = RxnString();
  final RxString height = ''.obs;
  final RxString weight = ''.obs;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the served profile into the form.
  Future<void> load() async {
    final generation = ++_loadGeneration;
    loadStatus.value = LoadStatus.loading;
    offline.value = false;
    saveStatus.value = ProfileSaveStatus.idle;
    saveError.value = null;
    phoneSaveFailed.value = false;
    try {
      final details = await _profileService.fetchProfile();
      if (generation != _loadGeneration) return;
      _apply(details);
      offline.value = _connectivity.offline.value;
      loadStatus.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (generation != _loadGeneration) return;
      loadStatus.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Profile edit load failed',
        tag: 'profile',
        error: error,
      );
    } catch (error) {
      if (generation != _loadGeneration) return;
      loadStatus.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Profile edit load failed',
        tag: 'profile',
        error: error,
      );
    }
  }

  ProfileFieldIssue? get nameProblem => nameIssue(name.value);

  ProfileFieldIssue? get birthDateProblem => birthDateIssue(birthDate.value);

  ProfileFieldIssue? get heightProblem => heightIssue(height.value);

  ProfileFieldIssue? get weightProblem => weightIssue(weight.value);

  bool get hasFieldIssue =>
      nameProblem != null ||
      birthDateProblem != null ||
      heightProblem != null ||
      weightProblem != null;

  /// Save is offered only for a loaded form with no field issue, never twice
  /// at once, and never while the form is the saved copy.
  bool get canSave =>
      loadStatus.value == LoadStatus.ready &&
      !offline.value &&
      !hasFieldIssue &&
      saveStatus.value != ProfileSaveStatus.saving;

  /// Whether the loaded form holds edits the phone has not kept.
  bool get isDirty =>
      loadStatus.value == LoadStatus.ready && _fields != _baseline.value;

  (String, String, String?, String, String) get _fields =>
      (name.value, birthDate.value, sex.value, height.value, weight.value);

  /// The initials the hero avatar draws; `?` when the name is empty.
  String get avatarInitials => initials(name.value);

  /// The page state OpenPencil names.
  ///
  /// Priority: the failed read, the saved copy, the save report (saving,
  /// cloud save failed, saved), then the first field issue in frame order
  /// (name, birth date, height, weight), then the empty form, then the filled
  /// form. OpenPencil draws no loading frame, so a read in flight shows the form.
  ProfileEditState get state {
    switch (loadStatus.value) {
      case LoadStatus.failed:
        return ProfileEditState.loadFailed;
      case LoadStatus.ready:
        if (offline.value) return ProfileEditState.offline;
      case LoadStatus.loading:
        break;
    }
    switch (saveStatus.value) {
      case ProfileSaveStatus.saving:
        return ProfileEditState.saving;
      case ProfileSaveStatus.cloudSaveFailed:
        return ProfileEditState.cloudSaveFailed;
      case ProfileSaveStatus.saved:
        return ProfileEditState.saved;
      case ProfileSaveStatus.idle:
        break;
    }
    switch (nameProblem) {
      case ProfileFieldIssue.nameTooLong:
        return ProfileEditState.nameTooLong;
      case ProfileFieldIssue.nameControlCharacters:
        return ProfileEditState.controlCharacters;
      case null:
      case ProfileFieldIssue.birthDateFormat:
      case ProfileFieldIssue.birthDateBefore1900:
      case ProfileFieldIssue.birthDateFuture:
      case ProfileFieldIssue.heightRange:
      case ProfileFieldIssue.weightRange:
        break;
    }
    switch (birthDateProblem) {
      case ProfileFieldIssue.birthDateFormat:
        return ProfileEditState.badDateFormat;
      case ProfileFieldIssue.birthDateBefore1900:
        return ProfileEditState.dateBefore1900;
      case ProfileFieldIssue.birthDateFuture:
        return ProfileEditState.dateInTheFuture;
      case null:
      case ProfileFieldIssue.nameTooLong:
      case ProfileFieldIssue.nameControlCharacters:
      case ProfileFieldIssue.heightRange:
      case ProfileFieldIssue.weightRange:
        break;
    }
    if (heightProblem == ProfileFieldIssue.heightRange) {
      return ProfileEditState.badHeight;
    }
    if (weightProblem == ProfileFieldIssue.weightRange) {
      return ProfileEditState.badWeight;
    }
    return _isEmpty ? ProfileEditState.empty : ProfileEditState.filled;
  }

  void setName(String value) => _edit(name, value);

  void setBirthDate(String value) => _edit(birthDate, value);

  void setHeight(String value) => _edit(height, value);

  void setWeight(String value) => _edit(weight, value);

  void setSex(String? value) {
    sex.value = value;
    phoneSaveFailed.value = false;
    _clearSaveStatus();
  }

  /// Writes the phone copy, then sends the PUT. A failed phone save keeps the
  /// form untouched and reports nothing saved; a failed PUT keeps the phone
  /// copy and offers Retry.
  Future<void> save() async {
    if (!canSave) return;
    final profile = _draft();
    saveStatus.value = ProfileSaveStatus.saving;
    phoneSaveFailed.value = false;
    try {
      await _storage.saveProfile(profile);
    } catch (error) {
      AppLogger.instance.log(
        'Profile edit phone save failed',
        tag: 'profile',
        error: error,
      );
      saveStatus.value = ProfileSaveStatus.idle;
      phoneSaveFailed.value = true;
      return;
    }
    _writeBack(profile);
    _baseline.value = _fields;
    await _submit(profile);
  }

  /// Re-sends only the PUT for the phone copy kept after a cloud failure.
  Future<void> retryCloud() async {
    if (saveStatus.value != ProfileSaveStatus.cloudSaveFailed) return;
    saveStatus.value = ProfileSaveStatus.saving;
    await _submit(_draft());
  }

  Future<void> _submit(UserProfile profile) async {
    try {
      saveError.value = null;
      await _profileService.submitProfile(profile);
      saveStatus.value = ProfileSaveStatus.saved;
    } catch (error) {
      AppLogger.instance.log(
        'Profile edit cloud save failed',
        tag: 'profile',
        error: error,
      );
      saveError.value = error is ApiException ? error : null;
      saveStatus.value = ProfileSaveStatus.cloudSaveFailed;
    }
  }

  void _edit(RxString field, String value) {
    field.value = value;
    phoneSaveFailed.value = false;
    _clearSaveStatus();
  }

  /// A new edit makes the last save report stale.
  void _clearSaveStatus() {
    if (saveStatus.value != ProfileSaveStatus.saving) {
      saveStatus.value = ProfileSaveStatus.idle;
    }
  }

  void _apply(UserProfileDetails details) {
    name.value = details.name ?? '';
    final birth = details.birthDate;
    birthDate.value = birth == null ? '' : dayKeyFor(birth);
    sex.value =
        details.sex == UserProfile.male || details.sex == UserProfile.female
        ? details.sex
        : null;
    height.value = _numberText(details.heightCm);
    weight.value = _numberText(details.weightKg);
    _baseline.value = _fields;
  }

  /// The phone copy carries the trimmed text and the parsed numbers; an empty
  /// field is null. Only called while no field has an issue.
  UserProfile _draft() {
    final birth = birthDate.value.trim();
    return UserProfile(
      name: _trimmedOrNull(name.value),
      birthDate: birth.isEmpty ? null : dayKeyToDate(birth),
      sex: sex.value,
      heightCm: _doubleOrNull(height.value),
      weightKg: _doubleOrNull(weight.value),
    );
  }

  /// Shows what the phone copy holds, so the form and the saved copy agree.
  void _writeBack(UserProfile profile) {
    name.value = profile.name ?? '';
    final birth = profile.birthDate;
    birthDate.value = birth == null ? '' : dayKeyFor(birth);
    height.value = _numberText(profile.heightCm);
    weight.value = _numberText(profile.weightKg);
  }

  bool get _isEmpty =>
      name.value.trim().isEmpty &&
      birthDate.value.trim().isEmpty &&
      height.value.trim().isEmpty &&
      weight.value.trim().isEmpty &&
      sex.value == null;

  static String _numberText(double? value) {
    if (value == null) return '';
    final rounded = value.roundToDouble();
    return value == rounded ? rounded.toInt().toString() : value.toString();
  }

  static String? _trimmedOrNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static double? _doubleOrNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : double.tryParse(trimmed);
  }
}
