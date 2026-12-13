import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_validator.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/app/modules/setup/controllers/setup_controller.dart';

class _MockSetupStateService extends Mock implements SetupStateService {}

class _MockBandSessionService extends Mock implements BandSessionService {}

class _MockProfileService extends Mock implements ProfileService {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});

  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

const _validKey = '4A9F 22B1 C0D3 8E7F 5A16 2C9B 44DE 10F2';
const _validKeyStored = '4a9f22b1c0d38e7f5a162c9b44de10f2';

void main() {
  late _MockSetupStateService setup;
  late _MockBandSessionService band;
  late _MockProfileService profile;
  late StreamController<BandRadioState> changes;

  setUpAll(() => registerFallbackValue(const UserProfile()));

  setUp(() {
    setup = _MockSetupStateService();
    band = _MockBandSessionService();
    profile = _MockProfileService();
    changes = StreamController<BandRadioState>.broadcast();
    when(() => setup.readProfile()).thenAnswer((_) async => null);
    when(() => setup.readAuthKey()).thenAnswer((_) async => null);
    when(
      () => band.bluetoothState(),
    ).thenAnswer((_) async => BandRadioState.off);
    when(() => band.bluetoothChanges).thenAnswer((_) => changes.stream);
    when(() => band.turnBluetoothOn()).thenAnswer((_) async {});
    when(() => profile.submitProfile(any())).thenAnswer((_) async {});
    Get.put<ProfileService>(profile);
  });

  tearDown(() async {
    await changes.close();
    Get.delete<ProfileService>(force: true);
  });

  SetupController controller() {
    final c = SetupController(setup: setup, band: band);
    addTearDown(c.onClose);
    return c;
  }

  group('About you', () {
    test('empty: no saved profile', () async {
      final c = controller();

      await c.load();

      expect(c.aboutYouLoad.value, LoadStatus.ready);
      expect(c.aboutYouState, AboutYouState.empty);
      expect(c.name.value, isEmpty);
      expect(c.birthDate.value, isEmpty);
      expect(c.sex.value, isNull);
      expect(c.height.value, isEmpty);
      expect(c.weight.value, isEmpty);
    });

    test('filled: a saved profile prefills every field', () async {
      when(() => setup.readProfile()).thenAnswer(
        (_) async => UserProfile(
          name: 'Anshu Tripathy',
          birthDate: DateTime.utc(1991, 6, 14),
          sex: UserProfile.male,
          heightCm: 178,
          weightKg: 72,
        ),
      );
      final c = controller();

      await c.load();

      expect(c.aboutYouState, AboutYouState.filled);
      expect(c.name.value, 'Anshu Tripathy');
      expect(c.birthDate.value, '1991-06-14');
      expect(c.sex.value, UserProfile.male);
      expect(c.height.value, '178');
      expect(c.weight.value, '72');
    });

    test('error: an invalid date and height block Continue', () async {
      final c = controller();
      await c.load();
      c.setBirthDate('1991-13-40');
      c.setHeight('400');

      expect(await c.continueAboutYou(), isFalse);

      expect(c.aboutYouState, AboutYouState.error);
      expect(c.birthDateProblem, ProfileFieldIssue.birthDateFormat);
      expect(c.heightProblem, ProfileFieldIssue.heightRange);
      verifyNever(() => setup.saveProfile(any()));
    });

    test('error clears back to filled when the values are fixed', () async {
      when(() => setup.saveProfile(any())).thenAnswer((_) async {});
      final c = controller();
      await c.load();
      c.setBirthDate('1991-13-40');
      c.setHeight('400');
      expect(await c.continueAboutYou(), isFalse);

      c.setBirthDate('1991-06-14');
      c.setHeight('178');

      expect(await c.continueAboutYou(), isTrue);
      expect(c.aboutYouState, AboutYouState.filled);
      verify(() => setup.saveProfile(any())).called(1);
    });

    test('Continue saves the typed profile on this phone', () async {
      when(() => setup.saveProfile(any())).thenAnswer((_) async {});
      final c = controller();
      await c.load();
      c.setName(' Anshu ');
      c.setBirthDate('1991-06-14');
      c.setSex(UserProfile.female);
      c.setHeight('171.5');
      c.setWeight('62');

      expect(await c.continueAboutYou(), isTrue);

      final saved =
          verify(() => setup.saveProfile(captureAny())).captured.single
              as UserProfile;
      expect(saved.name, 'Anshu');
      expect(saved.birthDate, DateTime.utc(1991, 6, 14));
      expect(saved.sex, UserProfile.female);
      expect(saved.heightCm, 171.5);
      expect(saved.weightKg, 62);
      verify(() => profile.submitProfile(any())).called(1);
    });

    test('can be skipped: Continue saves an empty profile', () async {
      when(() => setup.saveProfile(any())).thenAnswer((_) async {});
      final c = controller();
      await c.load();

      expect(await c.continueAboutYou(), isTrue);

      final saved =
          verify(() => setup.saveProfile(captureAny())).captured.single
              as UserProfile;
      expect(saved.name, isNull);
      expect(saved.birthDate, isNull);
      expect(saved.sex, isNull);
      expect(saved.heightCm, isNull);
      expect(saved.weightKg, isNull);
    });

    test('a failed profile read shows the empty state', () async {
      when(
        () => setup.readProfile(),
      ).thenAnswer((_) async => throw Exception('storage'));
      final c = controller();

      await c.load();

      expect(c.aboutYouLoad.value, LoadStatus.failed);
      expect(c.aboutYouState, AboutYouState.empty);
    });

    test('a failed local save is recorded without a Pen state', () async {
      when(
        () => setup.saveProfile(any()),
      ).thenAnswer((_) async => throw Exception('disk'));
      final c = controller();
      await c.load();
      c.setName('Anshu');

      expect(await c.continueAboutYou(), isFalse);

      expect(c.aboutYouSaveFailed.value, isTrue);
      expect(c.aboutYouState, AboutYouState.filled);
    });
  });

  group('Auth key', () {
    test('a saved key fills the field on load and can be saved again', () async {
      when(
        () => setup.readAuthKey(),
      ).thenAnswer((_) async => '4A9F22B1C0D38E7F5A162C9B44DE10F2');
      when(() => setup.saveAuthKey(any())).thenAnswer((_) async {});
      final c = controller();

      await c.load();

      expect(c.authKeyText.value, '4A9F22B1C0D38E7F5A162C9B44DE10F2');
      expect(await c.saveAuthKey(), isTrue);
    });

    test('a saved key does not replace what the user already typed', () async {
      when(
        () => setup.readAuthKey(),
      ).thenAnswer((_) async => '4A9F22B1C0D38E7F5A162C9B44DE10F2');
      final c = controller();
      c.setAuthKey('ABCD');

      await c.load();

      expect(c.authKeyText.value, 'ABCD');
    });

    test('empty: no error shown before Save', () async {
      final c = controller();
      await c.load();

      expect(c.authKeyState, AuthKeyState.empty);
      expect(c.authKeyProblem, AuthKeyIssue.wrongLength);
      expect(c.authKeyLength, 0);
    });

    test('wrong length: 28 hex characters', () async {
      final c = controller();
      await c.load();
      c.setAuthKey('4A9F 22B1 C0D3 8E7F 5A16 2C9B 44DE');

      expect(await c.saveAuthKey(), isFalse);

      expect(c.authKeyState, AuthKeyState.wrongLength);
      expect(c.authKeyProblem, AuthKeyIssue.wrongLength);
      expect(c.authKeyLength, 28);
      verifyNever(() => setup.saveAuthKey(any()));
    });

    test('not hex: a 32-character key with a non-hex letter', () async {
      final c = controller();
      await c.load();
      c.setAuthKey('4A9F 22B1 C0D3 8E7F 5A16 2C9B 44DE G7Z9');

      expect(await c.saveAuthKey(), isFalse);

      expect(c.authKeyState, AuthKeyState.notHex);
      expect(c.authKeyProblem, AuthKeyIssue.notHex);
      expect(c.authKeyLength, 32);
      verifyNever(() => setup.saveAuthKey(any()));
    });

    test('saving: the storage write is in flight', () async {
      final gate = Completer<void>();
      when(() => setup.saveAuthKey(any())).thenAnswer((_) => gate.future);
      final c = controller();
      await c.load();
      c.setAuthKey(_validKey);

      final saving = c.saveAuthKey();
      expect(c.authKeySaving.value, isTrue);
      expect(c.authKeyState, AuthKeyState.saving);

      gate.complete();
      expect(await saving, isTrue);
      expect(c.authKeySaving.value, isFalse);
      expect(c.authKeyState, AuthKeyState.empty);
      verify(() => setup.saveAuthKey(_validKeyStored)).called(1);
    });

    test('a second Save while saving does nothing', () async {
      final gate = Completer<void>();
      when(() => setup.saveAuthKey(any())).thenAnswer((_) => gate.future);
      final c = controller();
      await c.load();
      c.setAuthKey(_validKey);

      final first = c.saveAuthKey();
      expect(await c.saveAuthKey(), isFalse);

      gate.complete();
      expect(await first, isTrue);
      verify(() => setup.saveAuthKey(any())).called(1);
    });

    test('save failed: the storage refuses the key', () async {
      when(
        () => setup.saveAuthKey(any()),
      ).thenAnswer((_) async => throw Exception('storage'));
      final c = controller();
      await c.load();
      c.setAuthKey(_validKey);

      expect(await c.saveAuthKey(), isFalse);

      expect(c.authKeyState, AuthKeyState.saveFailed);
      expect(c.authKeySaveFailed.value, isTrue);
      expect(c.authKeyText.value, _validKey);
    });

    test('save failed clears when the key is edited', () async {
      when(
        () => setup.saveAuthKey(any()),
      ).thenAnswer((_) async => throw Exception('storage'));
      final c = controller();
      await c.load();
      c.setAuthKey(_validKey);
      expect(await c.saveAuthKey(), isFalse);

      c.setAuthKey('$_validKey 00');

      expect(c.authKeySaveFailed.value, isFalse);
      expect(c.authKeyState, AuthKeyState.wrongLength);
    });

    test('empty Save does nothing', () async {
      final c = controller();
      await c.load();

      expect(await c.saveAuthKey(), isFalse);

      expect(c.authKeyAttempted.value, isFalse);
      expect(c.authKeyState, AuthKeyState.empty);
      verifyNever(() => setup.saveAuthKey(any()));
    });
  });

  group('Bluetooth', () {
    test('off: the adapter is off', () async {
      final c = controller();

      await c.load();

      expect(c.bluetoothLoad.value, LoadStatus.ready);
      expect(c.bluetoothState, SetupBluetoothState.off);
    });

    test('turned on: the adapter is ready', () async {
      when(
        () => band.bluetoothState(),
      ).thenAnswer((_) async => BandRadioState.ready);
      final c = controller();

      await c.load();

      expect(c.bluetoothState, SetupBluetoothState.turnedOn);
    });

    test('requesting: the turn-on call is in flight', () async {
      final gate = Completer<void>();
      when(() => band.turnBluetoothOn()).thenAnswer((_) => gate.future);
      final c = controller();
      await c.load();

      final turningOn = c.turnOnBluetooth();
      expect(c.bluetoothRequesting.value, isTrue);
      expect(c.bluetoothState, SetupBluetoothState.requesting);

      gate.complete();
      await turningOn;
      expect(c.bluetoothState, SetupBluetoothState.off);

      changes.add(BandRadioState.ready);
      await pumpEventQueue();
      expect(c.bluetoothState, SetupBluetoothState.turnedOn);
    });

    test('adapter changes move the screen between off and on', () async {
      final c = controller();
      await c.load();

      changes.add(BandRadioState.ready);
      await pumpEventQueue();
      expect(c.bluetoothState, SetupBluetoothState.turnedOn);

      changes.add(BandRadioState.off);
      await pumpEventQueue();
      expect(c.bluetoothState, SetupBluetoothState.off);
    });

    test('a second turn-on while requesting does nothing', () async {
      final gate = Completer<void>();
      when(() => band.turnBluetoothOn()).thenAnswer((_) => gate.future);
      final c = controller();
      await c.load();

      final first = c.turnOnBluetooth();
      await c.turnOnBluetooth();

      gate.complete();
      await first;
      verify(() => band.turnBluetoothOn()).called(1);
    });

    test('a refused turn-on shows refused until the radio is ready', () async {
      when(
        () => band.turnBluetoothOn(),
      ).thenAnswer((_) async => throw Exception('permission'));
      final c = controller();
      await c.load();

      await c.turnOnBluetooth();

      expect(c.bluetoothState, SetupBluetoothState.refused);
      expect(c.bluetoothTurnOnFailed.value, isTrue);
      expect(c.bluetoothRequesting.value, isFalse);

      changes.add(BandRadioState.ready);
      await pumpEventQueue();
      expect(c.bluetoothState, SetupBluetoothState.turnedOn);
    });

    test('the radio turning on outside the app moves to turned on', () async {
      final c = controller();
      await c.load();
      expect(c.bluetoothState, SetupBluetoothState.off);

      changes.add(BandRadioState.ready);
      await pumpEventQueue();

      expect(c.bluetoothState, SetupBluetoothState.turnedOn);
    });

    test('turning on when the radio is already on ends turned on', () async {
      final c = controller();
      await c.load();
      expect(c.bluetoothState, SetupBluetoothState.off);
      // The adapter went on without a change event reaching the screen.
      when(
        () => band.bluetoothState(),
      ).thenAnswer((_) async => BandRadioState.ready);

      await c.turnOnBluetooth();

      expect(c.bluetoothState, SetupBluetoothState.turnedOn);
      expect(c.bluetoothRequesting.value, isFalse);
    });

    test('re-reading the adapter picks up a radio that is now on', () async {
      final c = controller();
      await c.load();
      when(
        () => band.bluetoothState(),
      ).thenAnswer((_) async => BandRadioState.ready);

      await c.loadBluetooth();

      expect(c.bluetoothState, SetupBluetoothState.turnedOn);
    });

    test('a failed adapter read stays off', () async {
      when(
        () => band.bluetoothState(),
      ).thenAnswer((_) async => throw Exception('adapter'));
      final c = controller();

      await c.load();

      expect(c.bluetoothLoad.value, LoadStatus.failed);
      expect(c.bluetoothState, SetupBluetoothState.off);
    });

    test('closing the controller stops listening to the adapter', () async {
      final c = SetupController(setup: setup, band: band);
      await c.load();
      expect(changes.hasListener, isTrue);

      c.onClose();

      expect(changes.hasListener, isFalse);
    });
  });
}
