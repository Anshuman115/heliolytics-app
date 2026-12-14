import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/services/strap/auth/auth_key_validator.dart';
import 'package:heliolytics/app/modules/auth_key/controllers/auth_key_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../auth_key_test_support.dart';

void main() {
  setUpAll(() => registerFallbackValue(''));
  tearDown(resetGetx);

  group('load', () {
    test('reads the stored key and shows it masked', () async {
      final controller = AuthKeyFixture.stored().put();

      await controller.load();

      expect(controller.state, AuthKeyPageState.keyShown);
      expect(controller.savedKey.value, authKeyValue);
      expect(controller.keyChars, 32);
      expect(controller.canSave, isTrue);
      expect(controller.canCommit, isTrue);
      expect(controller.showsPlainKey, isFalse);
      expect(controller.keyLines, [
        '\u2022' * 8,
        '\u2022' * 8,
        '\u2022' * 8,
        '\u2022' * 8,
      ]);
    });

    test('an empty phone is the empty frame', () async {
      final controller = AuthKeyFixture.empty().put();

      await controller.load();

      expect(controller.state, AuthKeyPageState.empty);
      expect(controller.hasKey, isFalse);
      expect(controller.keyLines, isEmpty);
      expect(controller.canSave, isFalse);
      expect(controller.canCommit, isFalse);
    });

    test('a refused read leaves the screen empty', () async {
      final fixture = AuthKeyFixture.empty();
      final controller = fixture.put();
      when(
        () => fixture.auth.read(),
      ).thenAnswer((_) async => throw StateError('no'));

      await controller.load();

      expect(controller.state, AuthKeyPageState.empty);
      expect(controller.savedKey.value, isNull);
    });

    test('the Zepp capability comes from its service', () async {
      final ready = AuthKeyFixture.zeppReady().put();
      await ready.load();
      expect(ready.canSignInWithZepp, isTrue);

      final empty = AuthKeyFixture.empty().put();
      await empty.load();
      expect(empty.canSignInWithZepp, isFalse);
    });

    test('a refused capability read reads as unavailable', () async {
      final fixture = AuthKeyFixture.empty();
      final controller = fixture.put();
      when(() => fixture.zepp.availability()).thenAnswer(
        (_) async => throw StateError('no fixture'),
      );

      await controller.load();

      expect(controller.canSignInWithZepp, isFalse);
    });
  });

  group('draft', () {
    test('a short draft is the wrong length frame, drawn plainly', () async {
      final controller = AuthKeyFixture.empty().put();
      await controller.load();

      controller.setDraft(authKeyShortValue);

      expect(controller.issue, AuthKeyIssue.wrongLength);
      expect(controller.state, AuthKeyPageState.wrongLength);
      expect(controller.keyChars, 16);
      expect(controller.canSave, isTrue);
      expect(controller.canCommit, isFalse);
      expect(controller.showsPlainKey, isTrue);
      expect(controller.keyLines, ['a3f29c41', 'd77b02e8']);
    });

    test('a non hex character is the not hex frame', () async {
      final controller = AuthKeyFixture.empty().put();
      await controller.load();

      controller.setDraft(authKeyNotHexValue);

      expect(controller.issue, AuthKeyIssue.notHex);
      expect(controller.state, AuthKeyPageState.notHex);
      expect(controller.canSave, isTrue);
      expect(controller.canCommit, isFalse);
      expect(controller.showsPlainKey, isTrue);
    });

    test('a full draft is the key shown frame in four masked lines', () async {
      final controller = AuthKeyFixture.empty().put();
      await controller.load();

      controller.setDraft(authKeyValue.toUpperCase());

      expect(controller.draft.value, authKeyValue);
      expect(controller.state, AuthKeyPageState.keyShown);
      expect(controller.keyLines, hasLength(4));
      expect(controller.keyLines.first, '\u2022' * 8);

      controller.toggleMasked();

      expect(controller.showsPlainKey, isTrue);
      expect(controller.keyLines, [
        'a3f29c41',
        'd77b02e8',
        '5b1ac6f0',
        '8d334e72',
      ]);
    });

    test('the eye flips the mask without touching the key', () async {
      final controller = AuthKeyFixture.stored().put();
      await controller.load();

      controller.toggleMasked();
      expect(controller.showsPlainKey, isTrue);
      expect(controller.keyLines.first, authKeyValue.substring(0, 8));

      controller.toggleMasked();
      expect(controller.showsPlainKey, isFalse);
      expect(controller.draft.value, isEmpty);
    });

    test('startEditing seeds draft from stored key and reveals plain text', () async {
      final controller = AuthKeyFixture.stored().put();
      await controller.load();

      controller.startEditing();

      expect(controller.editing.value, isTrue);
      expect(controller.hasDraft.value, isTrue);
      expect(controller.draft.value, authKeyValue);
      expect(controller.showsPlainKey, isTrue);
      expect(controller.masked.value, isFalse);
      expect(controller.state, AuthKeyPageState.keyShown);
    });

    test('clearDraft empties a stored key into the empty state', () async {
      final controller = AuthKeyFixture.stored().put();
      await controller.load();

      controller.clearDraft();

      expect(controller.hasDraft.value, isTrue);
      expect(controller.draft.value, isEmpty);
      expect(controller.keyText, isEmpty);
      expect(controller.hasKey, isFalse);
      expect(controller.issue, isNull);
      expect(controller.state, AuthKeyPageState.empty);
      expect(controller.canSave, isFalse);
    });

    test('an overlong 33-character draft reports wrongLength and blocks commit', () async {
      final controller = AuthKeyFixture.stored().put();
      await controller.load();

      controller.setDraft('${authKeyValue}e');

      expect(controller.keyChars, 33);
      expect(controller.issue, AuthKeyIssue.wrongLength);
      expect(controller.state, AuthKeyPageState.wrongLength);
      expect(controller.canSave, isTrue);
      expect(controller.canCommit, isFalse);
    });

    test('toggleMasked stops editing while keeping the edited draft', () async {
      final controller = AuthKeyFixture.stored().put();
      await controller.load();
      controller.startEditing();
      const edited = 'b3f29c41d77b02e85b1ac6f08d334e72';
      controller.setDraft(edited);

      controller.toggleMasked();

      expect(controller.editing.value, isFalse);
      expect(controller.masked.value, isTrue);
      expect(controller.draft.value, edited);
      expect(controller.keyText, edited);
      expect(controller.showsPlainKey, isFalse);

      controller.toggleMasked();

      expect(controller.showsPlainKey, isTrue);
      expect(controller.keyText, edited);
    });
  });

  group('state priority', () {
    test('saving outranks a draft problem', () async {
      final controller = AuthKeyFixture.empty().put();
      controller.setDraft(authKeyShortValue);
      controller.saveStatus.value = AuthKeySaveStatus.saving;

      expect(controller.state, AuthKeyPageState.saving);
    });

    test('a failed save outranks a draft problem', () async {
      final controller = AuthKeyFixture.empty().put();
      controller.setDraft(authKeyShortValue);
      controller.saveStatus.value = AuthKeySaveStatus.failed;

      expect(controller.state, AuthKeyPageState.saveFailed);
    });

    test('a finished save outranks a draft', () async {
      final controller = AuthKeyFixture.empty().put();
      controller.draft.value = authKeyShortValue;
      controller.saveStatus.value = AuthKeySaveStatus.saved;

      expect(controller.state, AuthKeyPageState.saved);
    });

    test('a draft problem outranks the empty field', () async {
      final controller = AuthKeyFixture.empty().put();
      controller.setDraft(authKeyNotHexValue);
      expect(controller.state, AuthKeyPageState.notHex);
    });
  });

  group('save', () {
    test('a full key is stored, handed to the strap and scheduled', () async {
      final fixture = AuthKeyFixture.empty();
      final controller = fixture.put();
      await controller.load();
      controller.setDraft(authKeyValue.toUpperCase());

      await controller.save();

      verify(() => fixture.auth.save(authKeyValue)).called(1);
      verify(() => fixture.band.pairingChanged()).called(1);
      verify(() => fixture.sync.scheduleAutoConnect()).called(1);
      expect(controller.state, AuthKeyPageState.saved);
      expect(controller.draft.value, isEmpty);
      expect(controller.hasDraft.value, isFalse);
      expect(controller.editing.value, isFalse);
      expect(controller.savedKey.value, authKeyValue);
      expect(controller.masked.value, isTrue);
      expect(controller.keyLines, hasLength(4));
    });

    test('the screen shows saving until the storage answers', () async {
      final fixture = AuthKeyFixture.saving();
      final controller = fixture.put();
      controller.setDraft(authKeyValue);

      unawaited(controller.save());

      expect(controller.state, AuthKeyPageState.saving);
      expect(controller.canSave, isFalse);
      verify(() => fixture.auth.save(authKeyValue)).called(1);
      verifyNever(() => fixture.band.pairingChanged());
    });

    test('a second tap while saving is ignored', () async {
      final fixture = AuthKeyFixture.saving();
      final controller = fixture.put();
      controller.setDraft(authKeyValue);

      unawaited(controller.save());
      unawaited(controller.save());

      verify(() => fixture.auth.save(authKeyValue)).called(1);
    });

    test('a storage failure is the failed frame, and stops there', () async {
      final fixture = AuthKeyFixture.saveFailed();
      final controller = fixture.put();
      controller.setDraft(authKeyValue);

      await controller.save();

      expect(controller.state, AuthKeyPageState.saveFailed);
      expect(controller.draft.value, authKeyValue);
      expect(controller.savedKey.value, isNull);
      verifyNever(() => fixture.band.pairingChanged());
      verifyNever(() => fixture.sync.scheduleAutoConnect());
    });

    test('a refused strap hand-off is the failed frame too', () async {
      final fixture = AuthKeyFixture.pairingFailed();
      final controller = fixture.put();
      controller.setDraft(authKeyValue);

      await controller.save();

      expect(controller.state, AuthKeyPageState.saveFailed);
      expect(controller.draft.value, authKeyValue);
      verify(() => fixture.auth.save(authKeyValue)).called(1);
      verify(() => fixture.band.pairingChanged()).called(1);
      verifyNever(() => fixture.sync.scheduleAutoConnect());
    });

    test('a refused auto connect still reports the save', () async {
      final fixture = AuthKeyFixture.empty();
      final controller = fixture.put();
      controller.setDraft(authKeyValue);
      when(
        () => fixture.sync.scheduleAutoConnect(),
      ).thenAnswer((_) async => throw StateError('no'));

      await controller.save();

      expect(controller.state, AuthKeyPageState.saved);
      verify(() => fixture.sync.scheduleAutoConnect()).called(1);
    });

    test('a short draft writes nothing', () async {
      final fixture = AuthKeyFixture.empty();
      final controller = fixture.put();
      controller.setDraft(authKeyShortValue);

      await controller.save();

      verifyNever(() => fixture.auth.save(any()));
      expect(controller.state, AuthKeyPageState.wrongLength);
    });

    test('a non hex draft writes nothing', () async {
      final fixture = AuthKeyFixture.empty();
      final controller = fixture.put();
      controller.setDraft(authKeyNotHexValue);

      await controller.save();

      verifyNever(() => fixture.auth.save(any()));
      expect(controller.state, AuthKeyPageState.notHex);
    });

    test('an empty screen writes nothing', () async {
      final fixture = AuthKeyFixture.empty();
      final controller = fixture.put();

      await controller.save();

      verifyNever(() => fixture.auth.save(any()));
      expect(controller.state, AuthKeyPageState.empty);
    });

    test('saving an unchanged stored key keeps it', () async {
      final fixture = AuthKeyFixture.stored();
      final controller = fixture.put();
      await controller.load();

      await controller.save();

      verify(() => fixture.auth.save(authKeyValue)).called(1);
      expect(controller.state, AuthKeyPageState.saved);
    });

    test('typing after a save drops the saved frame', () async {
      final fixture = AuthKeyFixture.empty();
      final controller = fixture.put();
      controller.setDraft(authKeyValue);
      await controller.save();

      controller.setDraft(authKeyShortValue);

      expect(controller.saveStatus.value, AuthKeySaveStatus.idle);
      expect(controller.state, AuthKeyPageState.wrongLength);
    });
  });

  group('filled from Zepp', () {
    test(
      'a key from Zepp is the filled frame, masked, and saves nothing',
      () async {
        final fixture = AuthKeyFixture.empty();
        final controller = fixture.put();
        await controller.load();

        controller.fillFromZepp(authKeyValue);

        expect(controller.state, AuthKeyPageState.filledFromZepp);
        expect(controller.zeppFilled.value, isTrue);
        expect(controller.keyText, authKeyValue);
        expect(controller.showsPlainKey, isFalse);
        expect(controller.canSave, isTrue);
        expect(controller.canCommit, isTrue);
        verifyNever(() => fixture.auth.save(any()));
      },
    );

    test('it replaces a stored key and normalises the new one', () async {
      final controller = AuthKeyFixture.stored().put();
      await controller.load();

      controller.fillFromZepp(' ${authKeyValue.toUpperCase()} ');

      expect(controller.state, AuthKeyPageState.filledFromZepp);
      expect(controller.keyText, authKeyValue);
      expect(controller.savedKey.value, authKeyValue);
    });

    test('typing over it is the typed frame again', () async {
      final controller = AuthKeyFixture.empty().put();
      await controller.load();
      controller.fillFromZepp(authKeyValue);

      controller.setDraft(authKeyShortValue);

      expect(controller.zeppFilled.value, isFalse);
      expect(controller.state, AuthKeyPageState.wrongLength);
    });

    test(
      'editing it shows the key plainly and a quiet blur returns it',
      () async {
        final controller = AuthKeyFixture.empty().put();
        await controller.load();
        controller.fillFromZepp(authKeyValue);

        controller.startEditing();
        expect(controller.state, AuthKeyPageState.keyShown);
        expect(controller.zeppFilled.value, isTrue);

        controller.stopEditing();
        expect(controller.state, AuthKeyPageState.filledFromZepp);
      },
    );

    test('clearing it ends the mark', () async {
      final controller = AuthKeyFixture.empty().put();
      await controller.load();
      controller.fillFromZepp(authKeyValue);

      controller.clearDraft();

      expect(controller.zeppFilled.value, isFalse);
      expect(controller.state, AuthKeyPageState.empty);
    });

    test('saving it uses the normal save and ends the mark', () async {
      final fixture = AuthKeyFixture.empty();
      final controller = fixture.put();
      await controller.load();
      controller.fillFromZepp(authKeyValue);

      await controller.save();

      verify(() => fixture.auth.save(authKeyValue)).called(1);
      expect(controller.zeppFilled.value, isFalse);
      expect(controller.state, AuthKeyPageState.saved);
    });

    test('a failed save keeps the key from Zepp for another try', () async {
      final fixture = AuthKeyFixture.saveFailed();
      final controller = fixture.put();
      await controller.load();
      controller.fillFromZepp(authKeyValue);

      await controller.save();

      expect(controller.state, AuthKeyPageState.saveFailed);
      expect(controller.zeppFilled.value, isTrue);
      expect(controller.keyText, authKeyValue);
    });

    test('a key from Zepp is ignored while a save runs', () async {
      final controller = AuthKeyFixture.saving().put();
      await controller.load();
      controller.setDraft(authKeyValue);
      unawaited(controller.save());
      await Future<void>.delayed(Duration.zero);

      controller.fillFromZepp(authKeyShortValue);

      expect(controller.state, AuthKeyPageState.saving);
      expect(controller.keyText, authKeyValue);
      expect(controller.zeppFilled.value, isFalse);
    });

    test('a failed save is cleared by a new key from Zepp', () async {
      final controller = AuthKeyFixture.saveFailed().put();
      await controller.load();
      controller.setDraft(authKeyValue);
      await controller.save();
      expect(controller.state, AuthKeyPageState.saveFailed);

      controller.fillFromZepp(authKeyValue);

      expect(controller.state, AuthKeyPageState.filledFromZepp);
    });
  });
}
