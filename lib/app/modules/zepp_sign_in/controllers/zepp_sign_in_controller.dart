import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/zepp_sign_in.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_validator.dart';
import 'package:heliolytics/app/data/services/strap/auth/zepp_sign_in_service.dart';

/// The Zepp sign-in frames OpenPencil draws, named after them.
enum ZeppSignInPageState {
  /// The email and password form, nothing sent yet.
  form,

  /// A sign-in is running.
  signingIn,

  /// The account has a strap with a usable key.
  found,

  /// Zepp refused the email and password.
  wrongPassword,

  /// Zepp could not be reached.
  noConnection,

  /// The account lists no strap.
  noStrap,

  /// The account lists straps, but none has a usable key.
  noKey,
}

/// Strap › Zepp sign-in: signs in once to fetch the strap's auth key and hands
/// it to the page that opened this one. It never saves the key itself.
///
/// The password is never kept here: the form holds it, and [signIn] takes it
/// for that one request. Nothing here logs the email or the password.
class ZeppSignInController extends GetxController {
  ZeppSignInController({required ZeppSignInService zepp}) : _zepp = zepp;

  /// OpenPencil's masked character, as the Auth key page draws it.
  static const String bullet = '\u2022';

  /// OpenPencil masks the key but for its last four characters.
  static const int visibleTail = 4;

  /// OpenPencil draws eight dots before the visible tail.
  static const int maskedHead = 8;

  final ZeppSignInService _zepp;

  /// The email as typed. It is not a secret.
  final RxString email = ''.obs;

  /// Whether the password field holds anything. The password itself stays in
  /// the form.
  final RxBool hasPassword = false.obs;

  /// True while a sign-in request is open.
  final RxBool signingIn = false.obs;

  /// What the last sign-in returned; null before one, after a failure and
  /// after [useAnotherAccount].
  final Rxn<ZeppAccount> account = Rxn<ZeppAccount>();

  /// Why the last sign-in failed; null otherwise.
  final Rxn<ZeppSignInFailure> failure = Rxn<ZeppSignInFailure>();

  /// Whether the found strap's key is drawn in full instead of masked.
  final RxBool keyRevealed = false.obs;

  int _generation = 0;
  bool _left = false;

  /// Sign in is offered with an email and a password, and never twice at
  /// once.
  bool get canSignIn =>
      email.value.trim().isNotEmpty && hasPassword.value && !signingIn.value;

  /// The frame this screen shows. First match wins: a running sign-in, then
  /// what the account holds (no strap, a keyed strap, no key), then the
  /// failure (wrong password, no connection), then the form.
  ZeppSignInPageState get state {
    if (signingIn.value) return ZeppSignInPageState.signingIn;
    final current = account.value;
    if (current != null) {
      if (current.devices.isEmpty) return ZeppSignInPageState.noStrap;
      if (current.keyedDevice != null) return ZeppSignInPageState.found;
      return ZeppSignInPageState.noKey;
    }
    return switch (failure.value) {
      ZeppWrongPassword() => ZeppSignInPageState.wrongPassword,
      ZeppNoConnection() => ZeppSignInPageState.noConnection,
      null => ZeppSignInPageState.form,
    };
  }

  /// The strap the account frames show: the first keyed one, else the first
  /// one listed. Null without an account or without a strap.
  ZeppDevice? get device {
    final current = account.value;
    if (current == null || current.devices.isEmpty) return null;
    return current.keyedDevice ?? current.devices.first;
  }

  /// The found strap's key as the validator normalises it, or null when the
  /// screen has no keyed strap.
  String? get key {
    if (state != ZeppSignInPageState.found) return null;
    return AuthKeyValidator.normalize(device!.authKey!);
  }

  /// The key as the Auth key row draws it: eight dots and the last four
  /// characters, or the whole key once [keyRevealed].
  String get shownKey {
    final value = key;
    if (value == null) return '';
    if (keyRevealed.value) return value;
    return bullet * maskedHead + value.substring(value.length - visibleTail);
  }

  /// Takes the email as typed and drops a failure: the next try is a new one.
  void setEmail(String value) {
    email.value = value;
    failure.value = null;
  }

  /// Notes whether the password field holds anything. The text itself is not
  /// kept, and a failure is dropped like [setEmail].
  void setPasswordFilled(bool filled) {
    hasPassword.value = filled;
    failure.value = null;
  }

  void toggleKeyRevealed() => keyRevealed.value = !keyRevealed.value;

  /// Signs in with the typed email and [password], once. A second call while
  /// one is open does nothing. A reply that arrives after the page was left,
  /// after [useAnotherAccount] or after a newer call started is dropped.
  ///
  /// Failures: [ZeppWrongPassword] and [ZeppNoConnection] set their frames;
  /// any other error is logged by type only and reads as no connection, since
  /// Zepp gave no answer. The form is kept in every failure, so Retry sends
  /// the same email and the password still in the field.
  Future<void> signIn(String password) async {
    if (!canSignIn || password.isEmpty) return;
    final generation = ++_generation;
    signingIn.value = true;
    failure.value = null;
    account.value = null;
    keyRevealed.value = false;
    try {
      final result = await _zepp.signIn(
        email: email.value.trim(),
        password: password,
      );
      if (_stale(generation)) return;
      account.value = result;
    } on ZeppSignInFailure catch (error) {
      if (_stale(generation)) return;
      failure.value = error;
    } catch (error) {
      if (_stale(generation)) return;
      AppLogger.instance.log(
        'Zepp sign in failed: ${error.runtimeType}',
        tag: 'zepp-sign-in',
      );
      failure.value = const ZeppNoConnection();
    }
    signingIn.value = false;
  }

  /// Back to an empty form, dropping any account or failure and any reply
  /// still on its way.
  void useAnotherAccount() {
    _generation++;
    signingIn.value = false;
    account.value = null;
    failure.value = null;
    keyRevealed.value = false;
    email.value = '';
    hasPassword.value = false;
  }

  /// Marks the page as left. True the first time only, so a double tap on a
  /// way out pops one page. A reply still on its way is dropped.
  bool leave() {
    if (_left) return false;
    _left = true;
    _generation++;
    return true;
  }

  /// The key to hand back to the page that opened this one, once. Null when
  /// no strap with a key was found or the page was already left.
  String? takeKey() {
    final value = key;
    if (value == null || !leave()) return null;
    return value;
  }

  bool _stale(int generation) => isClosed || generation != _generation;

  @override
  void onClose() {
    _generation++;
    super.onClose();
  }
}
