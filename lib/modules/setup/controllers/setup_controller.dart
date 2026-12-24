import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';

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

  /// The wire names of the fields typed on this step. A served profile never
  /// replaces them. Names, not the fields: two Rx with one value are equal.
  final Set<String> _typed = {};

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Prefills About you from the profile saved on this phone, then from the
  /// server's when it has one.
  Future<void> load() async {
    aboutYouLoad.value = LoadStatus.loading;
    try {
      _applyProfile(await _setup.readProfile());
      aboutYouLoad.value = LoadStatus.ready;
    } catch (_) {
      aboutYouLoad.value = LoadStatus.failed;
    }
    try {
      _applyProfile(await Get.find<ProfileService>().serverProfile());
    } catch (error) {
      AppLogger.instance.log(
        'Setup profile cloud read failed',
        tag: 'setup',
        error: error,
      );
    }
  }

  void _applyProfile(UserProfile? profile) {
    if (profile == null) return;
    final birth = profile.birthDate;
    _prefill('name', name, profile.name ?? '');
    _prefill('birthDate', birthDate, birth == null ? '' : dayKeyFor(birth));
    _prefill('sex', sex, profile.sex);
    _prefill('heightCm', height, _formatNumber(profile.heightCm));
    _prefill('weightKg', weight, _formatNumber(profile.weightKg));
  }

  void _prefill<T>(String key, Rx<T> field, T value) {
    if (!_typed.contains(key)) field.value = value;
  }

  void _type<T>(String key, Rx<T> field, T value) {
    _typed.add(key);
    field.value = value;
  }

  static String _formatNumber(double? value) {
    if (value == null) return '';
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toString();
  }

  void setName(String value) => _type('name', name, value);

  void setBirthDate(String value) => _type('birthDate', birthDate, value);

  void setSex(String? value) => _type('sex', sex, value);

  void setHeight(String value) => _type('heightCm', height, value);

  void setWeight(String value) => _type('weightKg', weight, value);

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
    unawaited(_submitProfile(profile, edited: {..._typed}));
    return true;
  }

  /// The local save completes onboarding; the cloud copy is best effort and
  /// never blocks the gate. A profile nobody typed here is sent only to a
  /// server that has none. A failure is logged, not drawn.
  Future<void> _submitProfile(
    UserProfile profile, {
    required Set<String> edited,
  }) async {
    try {
      final service = Get.find<ProfileService>();
      if (edited.isEmpty && await service.serverProfile() != null) return;
      await service.submitProfile(profile, edited: edited);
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
