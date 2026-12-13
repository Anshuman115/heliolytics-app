import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_validator.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';

/// The About you states drawn in Pen.
enum AboutYouState { empty, filled, error }

/// The Auth key states drawn in Pen.
enum AuthKeyState { empty, wrongLength, notHex, saving, saveFailed }

/// The Bluetooth states drawn in Pen.
enum SetupBluetoothState { off, requesting, turnedOn, refused }

/// Setup wizard data for Welcome, About you, Auth key and Bluetooth.
///
/// Welcome is static. About you reads and writes the profile kept on this
/// phone, Auth key validates and stores the strap key, and Bluetooth reads the
/// phone adapter and asks the OS to switch it on.
class SetupController extends GetxController {
  SetupController({
    required SetupStateService setup,
    required BandSessionService band,
  }) : _setup = setup,
       _band = band;

  final SetupStateService _setup;
  final BandSessionService _band;

  // About you.
  final name = ''.obs;
  final birthDate = ''.obs;
  final sex = RxnString();
  final height = ''.obs;
  final weight = ''.obs;
  final aboutYouAttempted = false.obs;
  final aboutYouSaveFailed = false.obs;
  final aboutYouLoad = LoadStatus.loading.obs;

  // Auth key.
  final authKeyText = ''.obs;
  final authKeyAttempted = false.obs;
  final authKeySaving = false.obs;
  final authKeySaveFailed = false.obs;

  // Bluetooth.
  final _radio = Rxn<BandRadioState>();
  final bluetoothRequesting = false.obs;
  final bluetoothTurnOnFailed = false.obs;
  final bluetoothLoad = LoadStatus.loading.obs;
  StreamSubscription<BandRadioState>? _bluetoothChanges;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  @override
  void onClose() {
    unawaited(_bluetoothChanges?.cancel());
    super.onClose();
  }

  /// Reads the saved profile and the phone's Bluetooth state, and starts
  /// listening for adapter changes.
  Future<void> load() async {
    _listenToBluetooth();
    await Future.wait<void>([loadAboutYou(), loadAuthKey(), loadBluetooth()]);
  }

  Future<void> loadAboutYou() async {
    aboutYouLoad.value = LoadStatus.loading;
    try {
      _applyProfile(await _setup.readProfile());
      aboutYouLoad.value = LoadStatus.ready;
    } catch (_) {
      aboutYouLoad.value = LoadStatus.failed;
    }
  }

  /// Puts the key saved on this phone in the Auth key field, so coming Back
  /// to the step does not ask for it again. A key the user already typed or
  /// pasted stays; a failed read leaves the field empty.
  Future<void> loadAuthKey() async {
    try {
      final saved = await _setup.readAuthKey();
      if (saved != null && authKeyText.value.isEmpty) authKeyText.value = saved;
    } catch (_) {
      // The field stays empty and the user pastes the key.
    }
  }

  Future<void> loadBluetooth() async {
    bluetoothLoad.value = LoadStatus.loading;
    try {
      _radio.value = await _band.bluetoothState();
      bluetoothLoad.value = LoadStatus.ready;
    } catch (_) {
      bluetoothLoad.value = LoadStatus.failed;
    }
  }

  void _listenToBluetooth() {
    _bluetoothChanges ??= _band.bluetoothChanges.listen((state) {
      _radio.value = state;
    });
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

  /// The key without the spaces the Pen groups it in.
  String get _compactAuthKey {
    final buffer = StringBuffer();
    for (final codeUnit in authKeyText.value.codeUnits) {
      if (codeUnit > 0x20) buffer.writeCharCode(codeUnit);
    }
    return buffer.toString();
  }

  void setAuthKey(String value) {
    authKeyText.value = value;
    authKeySaveFailed.value = false;
  }

  AuthKeyIssue? get authKeyProblem => AuthKeyValidator.issue(_compactAuthKey);

  /// The typed key length after the spaces the Pen groups it in.
  int get authKeyLength => _compactAuthKey.length;

  AuthKeyState get authKeyState {
    if (authKeySaving.value) return AuthKeyState.saving;
    if (authKeySaveFailed.value) return AuthKeyState.saveFailed;
    if (!authKeyAttempted.value) return AuthKeyState.empty;
    return switch (authKeyProblem) {
      AuthKeyIssue.wrongLength => AuthKeyState.wrongLength,
      AuthKeyIssue.notHex => AuthKeyState.notHex,
      null => AuthKeyState.empty,
    };
  }

  /// Validates and stores the key. Returns false while the key is empty,
  /// invalid or the storage refuses it.
  Future<bool> saveAuthKey() async {
    if (authKeySaving.value) return false;
    final key = _compactAuthKey;
    if (key.isEmpty) return false;
    authKeyAttempted.value = true;
    authKeySaveFailed.value = false;
    if (authKeyProblem != null) return false;

    authKeySaving.value = true;
    try {
      await _setup.saveAuthKey(AuthKeyValidator.normalize(key));
      return true;
    } catch (_) {
      authKeySaveFailed.value = true;
      return false;
    } finally {
      authKeySaving.value = false;
    }
  }

  SetupBluetoothState get bluetoothState {
    if (bluetoothRequesting.value) return SetupBluetoothState.requesting;
    if (_radio.value == BandRadioState.ready) {
      return SetupBluetoothState.turnedOn;
    }
    if (bluetoothTurnOnFailed.value) return SetupBluetoothState.refused;
    return SetupBluetoothState.off;
  }

  /// Asks Android to switch Bluetooth on. A refused request (for example the
  /// Nearby permission is not granted yet) shows the refused state. The
  /// adapter is read again afterwards, so a radio that was switched on outside
  /// the app shows as on.
  Future<void> turnOnBluetooth() async {
    if (bluetoothRequesting.value) return;
    bluetoothRequesting.value = true;
    bluetoothTurnOnFailed.value = false;
    try {
      await _band.turnBluetoothOn();
    } catch (_) {
      bluetoothTurnOnFailed.value = true;
    } finally {
      await loadBluetooth();
      bluetoothRequesting.value = false;
    }
  }
}
