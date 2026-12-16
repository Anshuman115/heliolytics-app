import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';

/// The About you states drawn in OpenPencil.
enum AboutYouState { empty, filled, error }

/// Setup wizard data for Welcome and About you.
///
/// Welcome is static. About you reads and writes the profile kept on this
/// phone. The Auth key step runs on the Auth key controller.
class SetupController extends GetxController {
  SetupController({required SetupStateService setup}) : _setup = setup;

  final SetupStateService _setup;

  // About you.
  final name = ''.obs;
  final birthDate = ''.obs;
  final sex = RxnString();
  final height = ''.obs;
  final weight = ''.obs;
  final aboutYouAttempted = false.obs;
  final aboutYouSaveFailed = false.obs;
  final aboutYouLoad = LoadStatus.loading.obs;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the saved profile to prefill About you.
  Future<void> load() async {
    aboutYouLoad.value = LoadStatus.loading;
    try {
      _applyProfile(await _setup.readProfile());
      aboutYouLoad.value = LoadStatus.ready;
    } catch (_) {
      aboutYouLoad.value = LoadStatus.failed;
    }
  }

  void _applyProfile(UserProfile? profile) {
    if (profile == null) return;
    name.value = profile.name ?? '';
    final birth = profile.birthDate;
    birthDate.value = birth == null ? '' : dayKeyFor(birth);
    sex.value = profile.sex;
    height.value = _formatNumber(profile.heightCm);
    weight.value = _formatNumber(profile.weightKg);
  }

  static String _formatNumber(double? value) {
    if (value == null) return '';
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toString();
  }

  void setName(String value) => name.value = value;

  void setBirthDate(String value) => birthDate.value = value;

  void setSex(String? value) => sex.value = value;

  void setHeight(String value) => height.value = value;

  void setWeight(String value) => weight.value = value;

  ProfileFieldIssue? get nameProblem => nameIssue(name.value);

  ProfileFieldIssue? get birthDateProblem => birthDateIssue(birthDate.value);

  ProfileFieldIssue? get heightProblem => heightIssue(height.value);

  ProfileFieldIssue? get weightProblem => weightIssue(weight.value);

  bool get aboutYouHasErrors =>
      nameProblem != null ||
      birthDateProblem != null ||
      heightProblem != null ||
      weightProblem != null;

  AboutYouState get aboutYouState {
    if (aboutYouAttempted.value && aboutYouHasErrors) {
      return AboutYouState.error;
    }
    final hasValue =
        name.value.trim().isNotEmpty ||
        birthDate.value.trim().isNotEmpty ||
        height.value.trim().isNotEmpty ||
        weight.value.trim().isNotEmpty ||
        sex.value != null;
    return hasValue ? AboutYouState.filled : AboutYouState.empty;
  }

  /// Validates and saves About you on this phone. Returns false while a field
  /// is invalid or the local save fails.
  Future<bool> continueAboutYou() async {
    aboutYouAttempted.value = true;
    aboutYouSaveFailed.value = false;
    if (aboutYouHasErrors) return false;

    final birth = birthDate.value.trim();
    final profile = UserProfile(
      name: _trimmedOrNull(name.value),
      birthDate: birth.isEmpty ? null : dayKeyToDate(birth),
      sex: sex.value,
      heightCm: _parseOrNull(height.value),
      weightKg: _parseOrNull(weight.value),
    );
    try {
      await _setup.saveProfile(profile);
    } catch (_) {
      aboutYouSaveFailed.value = true;
      return false;
    }
    unawaited(_submitProfile(profile));
    return true;
  }

  /// The local save completes onboarding; the cloud copy is best effort and
  /// never blocks the gate. A failure is logged, not drawn.
  Future<void> _submitProfile(UserProfile profile) async {
    try {
      await Get.find<ProfileService>().submitProfile(profile);
    } catch (error) {
      AppLogger.instance.log(
        'Setup profile cloud save failed',
        tag: 'setup',
        error: error,
      );
    }
  }

  static String? _trimmedOrNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static double? _parseOrNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : double.tryParse(trimmed);
  }
}
