import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/modules/setup/controllers/setup_controller.dart';

import '../../../../support/setup_state_support.dart'
    show MockSetupStateService;

class _MockProfileService extends Mock implements ProfileService {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});

  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

void main() {
  late MockSetupStateService setup;
  late _MockProfileService profile;

  setUpAll(() => registerFallbackValue(const UserProfile()));

  setUp(() {
    setup = MockSetupStateService();
    profile = _MockProfileService();
    when(() => setup.readProfile()).thenAnswer((_) async => null);
    when(() => profile.submitProfile(any())).thenAnswer((_) async {});
    Get.put<ProfileService>(profile);
  });

  tearDown(() {
    Get.delete<ProfileService>(force: true);
  });

  SetupController controller() {
    final c = SetupController(setup: setup);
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

    test(
      'a failed local save is recorded without an OpenPencil state',
      () async {
        when(
          () => setup.saveProfile(any()),
        ).thenAnswer((_) async => throw Exception('disk'));
        final c = controller();
        await c.load();
        c.setName('Anshu');

        expect(await c.continueAboutYou(), isFalse);

        expect(c.aboutYouSaveFailed.value, isTrue);
        expect(c.aboutYouState, AboutYouState.filled);
      },
    );
  });
}
