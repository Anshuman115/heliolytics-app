import 'dart:async';
import 'dart:math' as math;

import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_validator.dart';
import 'package:heliolytics/app/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';

/// The Auth key frames OpenPencil draws, named after them.
enum AuthKeyPageState {
  /// No stored key and nothing typed.
  empty,

  /// The typed key is not 32 characters.
  wrongLength,

  /// The typed key holds a character outside 0-9 and a-f.
  notHex,

  /// A key is on screen and readable.
  keyShown,

  /// The key came from Zepp sign-in and nothing was typed over it.
  filledFromZepp,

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

  /// OpenPencil draws the key in lines of eight characters.
  static const int groupSize = 8;

  /// OpenPencil's masked character.
  static const String bullet = '\u2022';

  final AuthKeyStorage _auth;
  final BandSessionService _band;
  final SyncOrchestratorService _sync;
  final ZeppSignInService _zepp;

  /// What the user typed since editing began; empty after a save or clear.
  final RxString draft = ''.obs;

  /// True once the user started editing or cleared a stored key.
  final RxBool hasDraft = false.obs;

  /// True while the user is actively editing the key in place.
  final RxBool editing = false.obs;

  /// The key kept in secure storage, read on open.
  final RxnString savedKey = RxnString();

  /// Whether the key is drawn as dots. OpenPencil draws an invalid draft plainly.
  final RxBool masked = true.obs;

  final Rx<AuthKeySaveStatus> saveStatus = AuthKeySaveStatus.idle.obs;

  /// True while the key on screen is the one Zepp sign-in returned. Typing,
  /// clearing and a finished save end it.
  final RxBool zeppFilled = false.obs;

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

  /// The key on screen: the draft while editing or cleared, else the stored
  /// key.
  String get keyText =>
      (hasDraft.value || draft.value.isNotEmpty)
          ? draft.value
          : (savedKey.value ?? '');

  /// The first problem with the draft, from the one validator. A stored key
  /// always passed it, and an empty cleared draft returns to the empty state.
  AuthKeyIssue? get issue =>
      (!hasDraft.value && draft.value.isEmpty) || keyText.isEmpty
          ? null
          : AuthKeyValidator.issue(keyText);

  /// Characters in [keyText] after the validator's normalisation.
  int get keyChars => AuthKeyValidator.normalize(keyText).length;

  bool get hasKey => keyText.isNotEmpty;

  /// OpenPencil draws dots once a full key is on screen, and plain text while
  /// editing, unmasked, or showing a validation error.
  bool get showsPlainKey => editing.value || issue != null || !masked.value;

  /// The key split into OpenPencil's lines of eight, masked unless [showsPlainKey].
  List<String> get keyLines {
    final chars = AuthKeyValidator.normalize(keyText);
    return [
      for (var start = 0; start < chars.length; start += groupSize)
        _line(chars.substring(start, math.min(start + groupSize, chars.length))),
    ];
  }

  String _line(String chunk) =>
      showsPlainKey ? chunk : List.filled(chunk.length, bullet).join();

  /// Save is offered while a key is on screen, and never twice at once. OpenPencil
  /// draws it enabled for an invalid draft; the tap then shows the error.
  bool get canSave => hasKey && saveStatus.value != AuthKeySaveStatus.saving;

  /// Save can go ahead: a full key with no problem.
  bool get canCommit => issue == null && keyChars == keyLength;

  bool get canSignInWithZepp => zeppSignInAvailable.value ?? false;

  /// The frame this screen shows. First match wins:
  /// the save report (saving, failed, saved), then the draft's problem in OpenPencil
  /// order (wrong length, not hex), then a key from Zepp that is not being
  /// edited, then the empty field, then the key shown.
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
    if (hasKey && zeppFilled.value && !editing.value) {
      return AuthKeyPageState.filledFromZepp;
    }
    return hasKey ? AuthKeyPageState.keyShown : AuthKeyPageState.empty;
  }

  /// Takes the key Zepp sign-in returned as the draft, masked, and marks it
  /// as filled in. It saves nothing; Save does that through [save]. Ignored
  /// while a save runs.
  void fillFromZepp(String key) {
    if (saveStatus.value == AuthKeySaveStatus.saving) return;
    draft.value = AuthKeyValidator.normalize(key);
    hasDraft.value = true;
    editing.value = false;
    masked.value = true;
    zeppFilled.value = true;
    _clearTerminalSaveStatus();
  }

  /// Opens in-place editing, seeding the draft from any stored key first.
  void startEditing() {
    if (!hasDraft.value && (savedKey.value?.isNotEmpty ?? false)) {
      draft.value = savedKey.value!;
      hasDraft.value = true;
    }
    editing.value = true;
    masked.value = false;
    _clearTerminalSaveStatus();
  }

  void stopEditing() => editing.value = false;

  /// Clears the draft (hiding any stored key behind it) to enter a fresh key.
  void clearDraft() {
    draft.value = '';
    hasDraft.value = true;
    editing.value = true;
    masked.value = false;
    zeppFilled.value = false;
    _clearTerminalSaveStatus();
  }

  /// Keeps the typed characters, normalised the way the validator reads them,
  /// and drops a stale save report.
  void setDraft(String value) {
    draft.value = AuthKeyValidator.normalize(
      value.replaceAll(RegExp(r'\s+'), ''),
    );
    hasDraft.value = true;
    zeppFilled.value = false;
    _clearTerminalSaveStatus();
  }

  void toggleMasked() {
    final next = !masked.value;
    masked.value = next;
    if (next) editing.value = false;
  }

  void _clearTerminalSaveStatus() {
    if (saveStatus.value == AuthKeySaveStatus.saved ||
        saveStatus.value == AuthKeySaveStatus.failed) {
      saveStatus.value = AuthKeySaveStatus.idle;
    }
  }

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
    hasDraft.value = false;
    editing.value = false;
    savedKey.value = key;
    masked.value = true;
    zeppFilled.value = false;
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
