import 'dart:async';
import 'dart:math' as math;

import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_validator.dart';
import 'package:heliolytics/app/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';

/// The Auth key frames Pen draws, named after them.
enum AuthKeyPageState {
  /// No stored key and nothing typed.
  empty,

  /// The typed key is not 32 characters.
  wrongLength,

  /// The typed key holds a character outside 0-9 and a-f.
  notHex,

  /// A key is on screen and readable.
  keyShown,

  /// A save is running.
  saving,

  /// The last save failed.
  saveFailed,

  /// The last save finished.
  saved,
}

/// What the last save reported.
enum AuthKeySaveStatus { idle, saving, failed, saved }

/// You & settings › Auth key: the stored strap key, its validation and the
/// save that hands the new key to the strap link.
class AuthKeyController extends GetxController {
  AuthKeyController({
    required AuthKeyStorage auth,
    required BandSessionService band,
    required SyncOrchestratorService sync,
    required ZeppSignInService zepp,
  }) : _auth = auth,
       _band = band,
       _sync = sync,
       _zepp = zepp;

  /// A full strap key, as `AuthKeyValidator` counts it.
  static const int keyLength = 32;

  /// Pen draws the key in lines of eight characters.
  static const int groupSize = 8;

  /// Pen's masked character.
  static const String bullet = '\u2022';

  final AuthKeyStorage _auth;
  final BandSessionService _band;
  final SyncOrchestratorService _sync;
  final ZeppSignInService _zepp;

  /// What the user typed since the screen opened; empty after a save.
  final RxString draft = ''.obs;

  /// The key kept in secure storage, read on open.
  final RxnString savedKey = RxnString();

  /// Whether the key is drawn as dots. Pen draws an invalid draft plainly.
  final RxBool masked = true.obs;

  final Rx<AuthKeySaveStatus> saveStatus = AuthKeySaveStatus.idle.obs;

  /// Whether Zepp sign in exists in this build, from its capability fixture.
  final RxnBool zeppSignInAvailable = RxnBool();

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the stored key and the Zepp sign in capability together. Neither
  /// failure stops the screen, so each is logged and left as it was.
  Future<void> load() async {
    await Future.wait([_readSavedKey(), _readZeppSignIn()]);
  }

  /// The key on screen: the draft while there is one, else the stored key.
  String get keyText =>
      draft.value.isNotEmpty ? draft.value : (savedKey.value ?? '');

  /// The first problem with the draft, from the one validator. A stored key
  /// always passed it, so this is null when nothing was typed.
  AuthKeyIssue? get issue =>
      draft.value.isEmpty ? null : AuthKeyValidator.issue(draft.value);

  /// Characters in [keyText] after the validator's normalisation.
  int get keyChars => AuthKeyValidator.normalize(keyText).length;

  bool get hasKey => keyText.isNotEmpty;

  /// Pen draws dots once a full key is on screen, and the draft plainly while
  /// it shows a validation error.
  bool get showsPlainKey => issue != null || !masked.value;

  /// The key split into Pen's lines of eight, masked unless [showsPlainKey].
  List<String> get keyLines {
    final chars = AuthKeyValidator.normalize(keyText);
    return [
      for (var start = 0; start < chars.length; start += groupSize)
        _line(chars.substring(start, math.min(start + groupSize, chars.length))),
    ];
  }

  String _line(String chunk) =>
      showsPlainKey ? chunk : List.filled(chunk.length, bullet).join();

  /// Save is offered while a key is on screen, and never twice at once. Pen
  /// draws it enabled for an invalid draft; the tap then shows the error.
  bool get canSave => hasKey && saveStatus.value != AuthKeySaveStatus.saving;

  /// Save can go ahead: a full key with no problem.
  bool get canCommit => issue == null && keyChars == keyLength;

  bool get canSignInWithZepp => zeppSignInAvailable.value ?? false;

  /// The frame this screen shows. First match wins:
  /// the save report (saving, failed, saved), then the draft's problem in Pen
  /// order (wrong length, not hex), then the empty field, then the key shown.
  AuthKeyPageState get state {
    switch (saveStatus.value) {
      case AuthKeySaveStatus.saving:
        return AuthKeyPageState.saving;
      case AuthKeySaveStatus.failed:
        return AuthKeyPageState.saveFailed;
      case AuthKeySaveStatus.saved:
        return AuthKeyPageState.saved;
      case AuthKeySaveStatus.idle:
        break;
    }
    switch (issue) {
      case AuthKeyIssue.wrongLength:
        return AuthKeyPageState.wrongLength;
      case AuthKeyIssue.notHex:
        return AuthKeyPageState.notHex;
      case null:
        break;
    }
    return hasKey ? AuthKeyPageState.keyShown : AuthKeyPageState.empty;
  }

  /// Keeps the typed characters, normalised the way the validator reads them,
  /// and drops a stale save report.
  void setDraft(String value) {
    draft.value = AuthKeyValidator.normalize(value);
    if (saveStatus.value == AuthKeySaveStatus.saved ||
        saveStatus.value == AuthKeySaveStatus.failed) {
      saveStatus.value = AuthKeySaveStatus.idle;
    }
  }

  void toggleMasked() => masked.value = !masked.value;

  /// Stores a full key, then hands it to the strap link and the sync service
  /// as the old screen did. A failed step leaves the draft for another try.
  Future<void> save() async {
    if (!canSave || !canCommit) return;
    final key = AuthKeyValidator.normalize(keyText);
    saveStatus.value = AuthKeySaveStatus.saving;
    try {
      await _auth.save(key);
    } catch (error) {
      _logFailed('Auth key save failed', error);
      saveStatus.value = AuthKeySaveStatus.failed;
      return;
    }
    try {
      await _band.pairingChanged();
    } catch (error) {
      _logFailed('Auth key pairing update failed', error);
      saveStatus.value = AuthKeySaveStatus.failed;
      return;
    }
    draft.value = '';
    savedKey.value = key;
    masked.value = true;
    unawaited(_scheduleAutoConnect());
    saveStatus.value = AuthKeySaveStatus.saved;
  }

  Future<void> _scheduleAutoConnect() async {
    try {
      await _sync.scheduleAutoConnect();
    } catch (error) {
      _logFailed('Auth key auto connect failed', error);
    }
  }

  Future<void> _readSavedKey() async {
    try {
      savedKey.value = await _auth.read();
    } catch (error) {
      _logFailed('Auth key read failed', error);
    }
  }

  Future<void> _readZeppSignIn() async {
    try {
      final capability = await _zepp.availability();
      zeppSignInAvailable.value = capability.available;
    } catch (error) {
      _logFailed('Zepp sign in capability failed', error);
    }
  }

  void _logFailed(String message, Object error) {
    AppLogger.instance.log(message, tag: 'auth-key', error: error);
  }
}
