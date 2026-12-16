import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/zepp_sign_in.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/controllers/zepp_sign_in_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../zepp_sign_in_test_support.dart';

void main() {
  tearDown(resetGetx);

  group('form', () {
    test('a fresh page is the form and signing in is not offered', () {
      final controller = ZeppSignInFixture().put(email: '', password: false);

      expect(controller.state, ZeppSignInPageState.form);
      expect(controller.canSignIn, isFalse);
      expect(controller.device, isNull);
      expect(controller.key, isNull);
    });

    test('signing in needs an email and a password', () {
      final fixture = ZeppSignInFixture();
      final controller = fixture.put(email: '  ', password: true);
      expect(controller.canSignIn, isFalse);

      controller.setEmail(zeppEmail);
      expect(controller.canSignIn, isTrue);

      controller.setPasswordFilled(false);
      expect(controller.canSignIn, isFalse);
    });

    test('an empty password sends nothing', () async {
      final fixture = ZeppSignInFixture()..returns(keyedAccount);
      final controller = fixture.put();

      await controller.signIn('');

      expect(controller.state, ZeppSignInPageState.form);
      verifyNever(
        () => fixture.zepp.signIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
    });
  });

  group('signingIn', () {
    test('a sign-in in flight is the signing in frame', () async {
      final fixture = ZeppSignInFixture();
      final reply = fixture.pending();
      final controller = fixture.put();

      final run = controller.signIn(zeppPassword);

      expect(controller.state, ZeppSignInPageState.signingIn);
      expect(controller.signingIn.value, isTrue);
      expect(controller.canSignIn, isFalse);
      reply.complete(keyedAccount);
      await run;
    });

    test('the request carries the trimmed email and the password', () async {
      final fixture = ZeppSignInFixture()..returns(keyedAccount);
      final controller = fixture.put(email: ' $zeppEmail ');

      await controller.signIn(zeppPassword);

      verify(
        () => fixture.zepp.signIn(email: zeppEmail, password: zeppPassword),
      ).called(1);
    });

    test('a double tap sends one request', () async {
      final fixture = ZeppSignInFixture();
      final reply = fixture.pending();
      final controller = fixture.put();

      final first = controller.signIn(zeppPassword);
      final second = controller.signIn(zeppPassword);
      reply.complete(keyedAccount);
      await Future.wait([first, second]);

      expect(fixture.signIns, 1);
      expect(controller.state, ZeppSignInPageState.found);
    });
  });

  group('found', () {
    test('an account with a keyed strap is the found frame', () async {
      final fixture = ZeppSignInFixture()..returns(keyedAccount);
      final controller = fixture.put();

      await controller.signIn(zeppPassword);

      expect(controller.state, ZeppSignInPageState.found);
      expect(controller.signingIn.value, isFalse);
      expect(controller.device?.name, 'Helio strap');
      expect(controller.device?.mac, zeppMac);
      expect(controller.key, zeppKey);
    });

    test(
      'the key is masked to eight dots and its last four characters',
      () async {
        final fixture = ZeppSignInFixture()..returns(keyedAccount);
        final controller = fixture.put();
        await controller.signIn(zeppPassword);

        expect(
          controller.shownKey,
          '\u2022\u2022\u2022\u2022\u2022\u2022\u2022\u2022a3f2',
        );

        controller.toggleKeyRevealed();
        expect(controller.shownKey, zeppKey);

        controller.toggleKeyRevealed();
        expect(controller.shownKey.endsWith('a3f2'), isTrue);
        expect(controller.shownKey.contains('\u2022'), isTrue);
      },
    );

    test('several straps use the first one with a key', () async {
      final fixture = ZeppSignInFixture()
        ..returns(
          const ZeppAccount(
            devices: [
              ZeppDevice(name: 'No key', mac: 'A'),
              ZeppDevice(name: 'Second', mac: 'B', authKey: zeppKey),
              ZeppDevice(name: 'Third', mac: 'C', authKey: zeppKey),
            ],
          ),
        );
      final controller = fixture.put();

      await controller.signIn(zeppPassword);

      expect(controller.state, ZeppSignInPageState.found);
      expect(controller.device?.name, 'Second');
    });

    test('the key comes back normalised', () async {
      final fixture = ZeppSignInFixture()
        ..returns(
          ZeppAccount(
            devices: [
              ZeppDevice(
                name: 'Helio strap',
                mac: zeppMac,
                authKey: ' ${zeppKey.toUpperCase()} ',
              ),
            ],
          ),
        );
      final controller = fixture.put();

      await controller.signIn(zeppPassword);

      expect(controller.key, zeppKey);
    });

    test('taking the key hands it over once', () async {
      final fixture = ZeppSignInFixture()..returns(keyedAccount);
      final controller = fixture.put();
      await controller.signIn(zeppPassword);

      expect(controller.takeKey(), zeppKey);
      expect(controller.takeKey(), isNull);
      expect(controller.leave(), isFalse);
    });
  });

  group('wrongPassword', () {
    test('a refused password is the wrong password frame', () async {
      final fixture = ZeppSignInFixture()..fails(const ZeppWrongPassword());
      final controller = fixture.put();

      await controller.signIn(zeppPassword);

      expect(controller.state, ZeppSignInPageState.wrongPassword);
      expect(controller.signingIn.value, isFalse);
      expect(controller.email.value, zeppEmail);
      expect(controller.hasPassword.value, isTrue);
      expect(controller.canSignIn, isTrue);
      expect(controller.key, isNull);
    });

    test('signing in again after it sends the same email', () async {
      final fixture = ZeppSignInFixture()..fails(const ZeppWrongPassword());
      final controller = fixture.put();
      await controller.signIn(zeppPassword);

      fixture.returns(keyedAccount);
      await controller.signIn(zeppPassword);

      expect(controller.state, ZeppSignInPageState.found);
      verify(
        () => fixture.zepp.signIn(email: zeppEmail, password: zeppPassword),
      ).called(2);
    });

    test('editing the email or the password drops the failure', () async {
      final fixture = ZeppSignInFixture()..fails(const ZeppWrongPassword());
      final controller = fixture.put();
      await controller.signIn(zeppPassword);
      controller.setPasswordFilled(true);
      expect(controller.state, ZeppSignInPageState.form);

      await controller.signIn(zeppPassword);
      expect(controller.state, ZeppSignInPageState.wrongPassword);
      controller.setEmail('other@example.com');
      expect(controller.state, ZeppSignInPageState.form);
    });
  });

  group('noConnection', () {
    test('an unreachable Zepp is the no connection frame', () async {
      final fixture = ZeppSignInFixture()..fails(const ZeppNoConnection());
      final controller = fixture.put();

      await controller.signIn(zeppPassword);

      expect(controller.state, ZeppSignInPageState.noConnection);
      expect(controller.signingIn.value, isFalse);
      expect(controller.canSignIn, isTrue);
    });

    test('retry sends the same email and the password again', () async {
      final fixture = ZeppSignInFixture()..fails(const ZeppNoConnection());
      final controller = fixture.put();
      await controller.signIn(zeppPassword);

      fixture.returns(keyedAccount);
      await controller.signIn(zeppPassword);

      expect(controller.state, ZeppSignInPageState.found);
      verify(
        () => fixture.zepp.signIn(email: zeppEmail, password: zeppPassword),
      ).called(2);
    });

    test(
      'an error that is not a Zepp failure reads as no connection',
      () async {
        final fixture = ZeppSignInFixture()..fails(StateError('boom'));
        final controller = fixture.put();

        await controller.signIn(zeppPassword);

        expect(controller.state, ZeppSignInPageState.noConnection);
      },
    );
  });

  group('noStrap and noKey', () {
    test('an account with no strap is the no strap frame', () async {
      final fixture = ZeppSignInFixture()..returns(noStrapAccount);
      final controller = fixture.put();

      await controller.signIn(zeppPassword);

      expect(controller.state, ZeppSignInPageState.noStrap);
      expect(controller.device, isNull);
      expect(controller.key, isNull);
      expect(controller.takeKey(), isNull);
    });

    test('a strap without a key is the no key frame', () async {
      final fixture = ZeppSignInFixture()..returns(noKeyAccount);
      final controller = fixture.put();

      await controller.signIn(zeppPassword);

      expect(controller.state, ZeppSignInPageState.noKey);
      expect(controller.device?.mac, zeppMac);
      expect(controller.key, isNull);
      expect(controller.takeKey(), isNull);
    });

    test('a key that is not 32 hex characters is no key', () async {
      final fixture = ZeppSignInFixture()
        ..returns(
          const ZeppAccount(
            devices: [
              ZeppDevice(name: 'Helio strap', mac: zeppMac, authKey: 'a3f2'),
            ],
          ),
        );
      final controller = fixture.put();

      await controller.signIn(zeppPassword);

      expect(controller.state, ZeppSignInPageState.noKey);
    });

    test('use another account returns to an empty form', () async {
      final fixture = ZeppSignInFixture()..returns(noStrapAccount);
      final controller = fixture.put();
      await controller.signIn(zeppPassword);

      controller.useAnotherAccount();

      expect(controller.state, ZeppSignInPageState.form);
      expect(controller.email.value, isEmpty);
      expect(controller.hasPassword.value, isFalse);
      expect(controller.account.value, isNull);
    });
  });

  group('priority', () {
    test('signing in wins over an earlier account', () async {
      final fixture = ZeppSignInFixture()..returns(keyedAccount);
      final controller = fixture.put();
      await controller.signIn(zeppPassword);
      expect(controller.state, ZeppSignInPageState.found);

      controller.useAnotherAccount();
      controller.setEmail(zeppEmail);
      controller.setPasswordFilled(true);
      final reply = fixture.pending();
      final run = controller.signIn(zeppPassword);

      expect(controller.state, ZeppSignInPageState.signingIn);
      expect(controller.account.value, isNull);
      reply.complete(noStrapAccount);
      await run;
      expect(controller.state, ZeppSignInPageState.noStrap);
    });

    test('an account wins over a failure left from before', () {
      final controller = ZeppSignInFixture().put();
      controller.failure.value = const ZeppNoConnection();
      controller.account.value = keyedAccount;

      expect(controller.state, ZeppSignInPageState.found);
    });
  });

  group('stale replies', () {
    test('a reply after the page was left is dropped', () async {
      final fixture = ZeppSignInFixture();
      final reply = fixture.pending();
      final controller = fixture.put();
      final run = controller.signIn(zeppPassword);

      expect(controller.leave(), isTrue);
      reply.complete(keyedAccount);
      await run;

      expect(controller.account.value, isNull);
      expect(controller.takeKey(), isNull);
    });

    test('a reply after the controller closed is dropped', () async {
      final fixture = ZeppSignInFixture();
      final reply = fixture.pending();
      final controller = fixture.put();
      final run = controller.signIn(zeppPassword);

      controller.onClose();
      reply.complete(keyedAccount);
      await run;

      expect(controller.account.value, isNull);
      expect(controller.failure.value, isNull);
    });

    test('an older reply never replaces a newer attempt', () async {
      final fixture = ZeppSignInFixture();
      final first = Completer<ZeppAccount>();
      final second = Completer<ZeppAccount>();
      final controller = fixture.put();
      fixture.answers(() => first.future);
      final olderRun = controller.signIn(zeppPassword);

      controller.useAnotherAccount();
      controller.setEmail(zeppEmail);
      controller.setPasswordFilled(true);
      fixture.answers(() => second.future);
      final newerRun = controller.signIn(zeppPassword);

      second.complete(noStrapAccount);
      await newerRun;
      first.complete(keyedAccount);
      await olderRun;

      expect(controller.state, ZeppSignInPageState.noStrap);
      expect(controller.account.value, same(noStrapAccount));
    });

    test('an older failure never replaces a newer account', () async {
      final fixture = ZeppSignInFixture();
      final first = Completer<ZeppAccount>();
      final controller = fixture.put();
      fixture.answers(() => first.future);
      final olderRun = controller.signIn(zeppPassword);

      controller.useAnotherAccount();
      controller.setEmail(zeppEmail);
      controller.setPasswordFilled(true);
      fixture.returns(keyedAccount);
      await controller.signIn(zeppPassword);
      first.completeError(const ZeppWrongPassword());
      await olderRun;

      expect(controller.state, ZeppSignInPageState.found);
      expect(controller.failure.value, isNull);
    });

    test('using another account drops a reply still on its way', () async {
      final fixture = ZeppSignInFixture();
      final reply = fixture.pending();
      final controller = fixture.put();
      final run = controller.signIn(zeppPassword);

      controller.useAnotherAccount();
      reply.complete(keyedAccount);
      await run;

      expect(controller.state, ZeppSignInPageState.form);
      expect(controller.signingIn.value, isFalse);
    });
  });

  group('leaving', () {
    test('a double tap on a way out leaves once', () {
      final controller = ZeppSignInFixture().put();

      expect(controller.leave(), isTrue);
      expect(controller.leave(), isFalse);
    });
  });

  group('privacy', () {
    test('the password and email never reach the log', () async {
      for (final error in <Object>[
        const ZeppWrongPassword(),
        const ZeppNoConnection(),
        // An error whose text carries the request, as a client's could.
        StateError('POST login email=$zeppEmail password=$zeppPassword'),
      ]) {
        final fixture = ZeppSignInFixture()..fails(error);
        final controller = fixture.put();

        await controller.signIn(zeppPassword);
        resetGetx();
      }

      final lines = AppLogger.instance.talker.history
          .map((entry) => entry.generateTextMessage())
          .join('\n');
      expect(lines, contains('Zepp sign in failed: StateError'));
      expect(lines, isNot(contains(zeppPassword)));
      expect(lines, isNot(contains(zeppEmail)));
    });
  });
}
