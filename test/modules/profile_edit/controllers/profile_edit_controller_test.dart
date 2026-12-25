import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/modules/profile_edit/controllers/profile_edit_controller.dart';
import '../profile_edit_test_support.dart';

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));

  late MockProfileService profile;
  late MockUserProfileStorage storage;
  late ConnectivityState connectivity;

  setUp(() {
    connectivity = ConnectivityState();
    profile = MockProfileService();
    storage = MockUserProfileStorage();
    when(
      () => profile.fetchProfile(),
    ).thenAnswer((_) async => filledProfileDetails());
    when(() => storage.saveProfile(any())).thenAnswer((_) async {});
    when(() => profile.submitProfile(any())).thenAnswer((_) async {});
  });

  ProfileEditController build() => ProfileEditController(
    profile: profile,
    storage: storage,
    connectivity: connectivity,
  );

  Future<ProfileEditController> loaded() async {
    final controller = build();
    await controller.load();
    return controller;
  }

  group('load', () {
    test('starts loading and fills the form from the served profile', () async {
      final controller = build();
      expect(controller.loadStatus.value, LoadStatus.loading);

      await controller.load();

      expect(controller.loadStatus.value, LoadStatus.ready);
      expect(controller.name.value, 'Anshu Tripathy');
      expect(controller.birthDate.value, '1991-06-14');
      expect(controller.sex.value, UserProfile.male);
      expect(controller.height.value, '178');
      expect(controller.weight.value, '72');
      expect(controller.state, ProfileEditState.filled);
      expect(controller.canSave, isTrue);
    });

    test('keeps a decimal height as typed', () async {
      when(() => profile.fetchProfile()).thenAnswer(
        (_) async => const UserProfileDetails(name: 'Ada', heightCm: 171.5),
      );
      final controller = build();

      await controller.load();

      expect(controller.height.value, '171.5');
    });

    test('the served empty profile is the empty state', () async {
      when(
        () => profile.fetchProfile(),
      ).thenAnswer((_) async => const UserProfileDetails());
      final controller = build();

      await controller.load();

      expect(controller.state, ProfileEditState.empty);
      expect(controller.avatarInitials, '?');
    });

    test('an unknown sex is not selected', () async {
      when(
        () => profile.fetchProfile(),
      ).thenAnswer((_) async => const UserProfileDetails(sex: 'other'));
      final controller = build();

      await controller.load();

      expect(controller.sex.value, isNull);
    });

    test('a load that never arrives leaves loading', () async {
      final pending = Completer<UserProfileDetails>();
      when(() => profile.fetchProfile()).thenAnswer((_) => pending.future);
      final controller = build();

      final load = controller.load();

      expect(controller.loadStatus.value, LoadStatus.loading);
      pending.complete(filledProfileDetails());
      await load;
      expect(controller.loadStatus.value, LoadStatus.ready);
    });

    test('a server failure reports failed and blocks Save', () async {
      when(() => profile.fetchProfile()).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/profile',
        ),
      );
      final controller = build();

      await controller.load();

      expect(controller.loadStatus.value, LoadStatus.failed);
      expect(controller.state, ProfileEditState.loadFailed);
      expect(controller.canSave, isFalse);
    });
  });

  group('stale reads and server errors', () {
    test('a newer read beats a slower earlier one', () async {
      final slow = Completer<UserProfileDetails>();
      final calls = <Completer<UserProfileDetails>>[slow];
      when(() => profile.fetchProfile()).thenAnswer((_) {
        if (calls.isNotEmpty) return calls.removeAt(0).future;
        return Future.value(const UserProfileDetails(name: 'Newer'));
      });
      final controller = build();

      final first = controller.load();
      await controller.load();
      slow.complete(const UserProfileDetails(name: 'Older'));
      await first;

      expect(controller.name.value, 'Newer');
      expect(controller.loadStatus.value, LoadStatus.ready);
    });

    test(
      'a failed save keeps the draft and the server code and message',
      () async {
        when(() => profile.submitProfile(any())).thenThrow(
          const ApiException(
            type: ApiFailureType.clientError,
            path: '/api/profile',
            statusCode: 422,
            code: 'invalid_profile',
            message: 'Profile is invalid',
          ),
        );
        final controller = await loaded();
        controller.setHeight('180');

        await controller.save();

        expect(controller.saveStatus.value, ProfileSaveStatus.cloudSaveFailed);
        expect(controller.height.value, '180');
        expect(controller.saveError.value?.code, 'invalid_profile');
        expect(controller.saveError.value?.message, 'Profile is invalid');
      },
    );
  });

  group('field issues', () {
    test('name length: 100 characters pass, 101 fail', () async {
      final controller = await loaded();

      controller.setName('a' * 100);
      expect(controller.nameProblem, isNull);
      expect(controller.state, ProfileEditState.filled);

      controller.setName('a' * 101);
      expect(controller.nameProblem, ProfileFieldIssue.nameTooLong);
      expect(controller.state, ProfileEditState.nameTooLong);
    });

    test('control characters are reported', () async {
      final controller = await loaded();

      controller.setName('Anshu\u0000Tripathy');
      expect(controller.nameProblem, ProfileFieldIssue.nameControlCharacters);
      expect(controller.state, ProfileEditState.controlCharacters);

      controller.setName('Anshu\nTripathy');
      expect(controller.nameProblem, ProfileFieldIssue.nameControlCharacters);
    });

    test('a date that is not YYYY-MM-DD is reported', () async {
      final controller = await loaded();

      controller.setBirthDate('14/06/1991');

      expect(controller.birthDateProblem, ProfileFieldIssue.birthDateFormat);
      expect(controller.state, ProfileEditState.badDateFormat);
    });

    test('1899-12-31 and 1900-01-01 are before the allowed date', () async {
      final controller = await loaded();

      controller.setBirthDate('1899-12-31');
      expect(
        controller.birthDateProblem,
        ProfileFieldIssue.birthDateBefore1900,
      );
      expect(controller.state, ProfileEditState.dateBefore1900);

      controller.setBirthDate('1900-01-01');
      expect(
        controller.birthDateProblem,
        ProfileFieldIssue.birthDateBefore1900,
      );

      controller.setBirthDate('1900-01-02');
      expect(controller.birthDateProblem, isNull);
      expect(controller.state, ProfileEditState.filled);
    });

    test('today is allowed and tomorrow in IST is not', () async {
      final controller = await loaded();
      final today = dayKeyFor(istToday());
      final tomorrow = dayKeyFor(istToday().add(const Duration(days: 1)));

      controller.setBirthDate(today);
      expect(controller.birthDateProblem, isNull);

      controller.setBirthDate(tomorrow);
      expect(controller.birthDateProblem, ProfileFieldIssue.birthDateFuture);
      expect(controller.state, ProfileEditState.dateInTheFuture);
    });

    test('height: 49 and 251 fail, 50 and 250 pass', () async {
      final controller = await loaded();

      controller.setHeight('49');
      expect(controller.heightProblem, ProfileFieldIssue.heightRange);
      expect(controller.state, ProfileEditState.badHeight);

      controller.setHeight('251');
      expect(controller.heightProblem, ProfileFieldIssue.heightRange);

      controller.setHeight('50');
      expect(controller.heightProblem, isNull);
      expect(controller.state, ProfileEditState.filled);

      controller.setHeight('250');
      expect(controller.heightProblem, isNull);
    });

    test('weight: 19 and 301 fail, 20 and 300 pass', () async {
      final controller = await loaded();

      controller.setWeight('19');
      expect(controller.weightProblem, ProfileFieldIssue.weightRange);
      expect(controller.state, ProfileEditState.badWeight);

      controller.setWeight('301');
      expect(controller.weightProblem, ProfileFieldIssue.weightRange);

      controller.setWeight('20');
      expect(controller.weightProblem, isNull);
      expect(controller.state, ProfileEditState.filled);

      controller.setWeight('300');
      expect(controller.weightProblem, isNull);
    });

    test('an issue blocks Save', () async {
      final controller = await loaded();
      controller.setHeight('49');

      expect(controller.canSave, isFalse);
      await controller.save();

      verifyNever(() => storage.saveProfile(any()));
      verifyNever(() => profile.submitProfile(any()));
    });

    test('the name issue wins over the weight issue', () async {
      final controller = await loaded();
      controller.setName('a' * 101);
      controller.setWeight('301');

      expect(controller.state, ProfileEditState.nameTooLong);
    });

    test('the date issue wins over the height issue', () async {
      final controller = await loaded();
      controller.setBirthDate('14/06/1991');
      controller.setHeight('49');

      expect(controller.state, ProfileEditState.badDateFormat);
    });
  });

  group('save', () {
    test('writes the phone copy before the PUT and ends saved', () async {
      final controller = await loaded();
      controller.setName('Anshuman Tripathy');
      controller.setHeight('179');

      await controller.save();

      expect(controller.saveStatus.value, ProfileSaveStatus.saved);
      expect(controller.state, ProfileEditState.saved);
      final results = verifyInOrder([
        () => storage.saveProfile(captureAny()),
        () => profile.submitProfile(any()),
      ]);
      final phoneCopy = results.first.captured.single as UserProfile;
      expect(phoneCopy.name, 'Anshuman Tripathy');
      expect(phoneCopy.heightCm, 179);
      expect(phoneCopy.birthDate, DateTime.utc(1991, 6, 14));
    });

    test('an unchanged save sends height and weight again', () async {
      final controller = await loaded();

      await controller.save();

      final sent =
          verify(() => profile.submitProfile(captureAny())).captured.single
              as UserProfile;
      expect(sent.heightCm, 178);
      expect(sent.weightKg, 72);
    });

    test('sends trimmed text and nulls for empty fields', () async {
      final controller = await loaded();
      controller.setName('  Ada  ');
      controller.setBirthDate('');
      controller.setHeight('');
      controller.setWeight('');
      controller.setSex(null);

      await controller.save();

      final phoneCopy =
          verify(() => storage.saveProfile(captureAny())).captured.single
              as UserProfile;
      expect(phoneCopy.name, 'Ada');
      expect(phoneCopy.birthDate, isNull);
      expect(phoneCopy.sex, isNull);
      expect(phoneCopy.heightCm, isNull);
      expect(phoneCopy.weightKg, isNull);
      expect(controller.name.value, 'Ada');
    });

    test(
      'shows saving while the PUT is in flight and ignores a second tap',
      () async {
        final put = Completer<void>();
        when(() => profile.submitProfile(any())).thenAnswer((_) => put.future);
        final controller = await loaded();

        final save = controller.save();
        expect(controller.saveStatus.value, ProfileSaveStatus.saving);
        expect(controller.state, ProfileEditState.saving);

        await controller.save();
        put.complete();
        await save;

        expect(controller.saveStatus.value, ProfileSaveStatus.saved);
        verify(() => storage.saveProfile(any())).called(1);
        verify(() => profile.submitProfile(any())).called(1);
      },
    );

    test(
      'a failed PUT keeps the phone copy and reports the cloud failure',
      () async {
        when(() => profile.submitProfile(any())).thenThrow(
          const ApiException(
            type: ApiFailureType.serverError,
            path: '/api/profile',
          ),
        );
        final controller = await loaded();
        controller.setName('Anshuman Tripathy');

        await controller.save();

        expect(controller.saveStatus.value, ProfileSaveStatus.cloudSaveFailed);
        expect(controller.state, ProfileEditState.cloudSaveFailed);
        expect(controller.name.value, 'Anshuman Tripathy');
        final phoneCopy =
            verify(() => storage.saveProfile(captureAny())).captured.single
                as UserProfile;
        expect(phoneCopy.name, 'Anshuman Tripathy');
      },
    );

    test(
      'a failed phone save reports nothing saved and skips the PUT',
      () async {
        when(
          () => storage.saveProfile(any()),
        ).thenAnswer((_) async => throw StateError('disk full'));
        final controller = await loaded();

        await controller.save();

        expect(controller.saveStatus.value, ProfileSaveStatus.idle);
        expect(controller.state, ProfileEditState.filled);
        verifyNever(() => profile.submitProfile(any()));
      },
    );

    test('an edit after saving clears the saved report', () async {
      final controller = await loaded();
      await controller.save();
      expect(controller.state, ProfileEditState.saved);

      controller.setName('Ada');

      expect(controller.saveStatus.value, ProfileSaveStatus.idle);
      expect(controller.state, ProfileEditState.filled);
    });
  });

  group('retryCloud', () {
    test('re-sends only the PUT and ends saved', () async {
      var puts = 0;
      when(() => profile.submitProfile(any())).thenAnswer((_) async {
        puts++;
        if (puts == 1) {
          throw const ApiException(
            type: ApiFailureType.serverError,
            path: '/api/profile',
          );
        }
      });
      final controller = await loaded();
      await controller.save();
      expect(controller.state, ProfileEditState.cloudSaveFailed);
      clearInteractions(profile);
      clearInteractions(storage);

      await controller.retryCloud();

      verifyNever(() => storage.saveProfile(any()));
      verify(() => profile.submitProfile(any())).called(1);
      expect(controller.saveStatus.value, ProfileSaveStatus.saved);
      expect(controller.state, ProfileEditState.saved);
    });

    test('a failed retry stays on the cloud failure', () async {
      when(() => profile.submitProfile(any())).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/profile',
        ),
      );
      final controller = await loaded();
      await controller.save();

      await controller.retryCloud();

      expect(controller.saveStatus.value, ProfileSaveStatus.cloudSaveFailed);
      verify(() => storage.saveProfile(any())).called(1);
    });

    test('does nothing unless the last PUT failed', () async {
      final controller = await loaded();

      await controller.retryCloud();

      verifyNever(() => profile.submitProfile(any()));
      expect(controller.state, ProfileEditState.filled);
    });
  });

  test('the avatar initials come from the name', () async {
    final controller = await loaded();

    controller.setName('Anshu Tripathy');
    expect(controller.avatarInitials, 'AT');

    controller.setName('');
    expect(controller.avatarInitials, '?');
  });

  group('offline and failed reads', () {
    test('a saved copy loads as offline and blocks Save', () async {
      connectivity.markSavedCopy(DateTime.utc(2026, 12, 11, 5, 49));
      final controller = await loaded();

      expect(controller.loadStatus.value, LoadStatus.ready);
      expect(controller.offline.value, isTrue);
      expect(controller.state, ProfileEditState.offline);
      expect(controller.name.value, 'Anshu Tripathy');
      expect(controller.canSave, isFalse);

      await controller.save();

      verifyNever(() => storage.saveProfile(any()));
      verifyNever(() => profile.submitProfile(any()));
    });

    test('a read from the server is not offline', () async {
      final controller = await loaded();

      expect(controller.offline.value, isFalse);
      expect(controller.state, ProfileEditState.filled);
    });

    for (final failure in <String, Object>{
      'a server error': const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/profile',
      ),
      'a 404': const ApiException(
        type: ApiFailureType.notFound,
        path: '/api/profile',
        statusCode: 404,
      ),
      'a 405': const ApiException(
        type: ApiFailureType.clientError,
        path: '/api/profile',
        statusCode: 405,
      ),
      'a network failure with no saved copy': DioException.connectionError(
        requestOptions: RequestOptions(path: '/api/profile'),
        reason: 'offline',
      ),
    }.entries) {
      test('${failure.key} is a failed load with no form', () async {
        when(() => profile.fetchProfile()).thenThrow(failure.value);
        final controller = build();

        await controller.load();

        expect(controller.loadStatus.value, LoadStatus.failed);
        expect(controller.offline.value, isFalse);
        expect(controller.state, ProfileEditState.loadFailed);
        expect(controller.canSave, isFalse);
      });
    }

    test('Try again after a failure loads the profile', () async {
      when(() => profile.fetchProfile()).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/profile',
        ),
      );
      final controller = build();
      await controller.load();
      expect(controller.state, ProfileEditState.loadFailed);

      when(
        () => profile.fetchProfile(),
      ).thenAnswer((_) async => filledProfileDetails());
      await controller.load();

      expect(controller.state, ProfileEditState.filled);
      expect(controller.name.value, 'Anshu Tripathy');
    });

    test('Retry from the saved copy loads the served profile', () async {
      connectivity.markSavedCopy(DateTime.utc(2026, 12, 11, 5, 49));
      final controller = await loaded();
      expect(controller.state, ProfileEditState.offline);

      when(() => profile.fetchProfile()).thenAnswer((_) async {
        connectivity.markNetworkReply();
        return const UserProfileDetails(name: 'Ana');
      });
      await controller.load();

      expect(controller.offline.value, isFalse);
      expect(controller.name.value, 'Ana');
      expect(controller.canSave, isTrue);
    });

    test('a stale reply does not replace a newer one', () async {
      final first = Completer<UserProfileDetails>();
      final second = Completer<UserProfileDetails>();
      final replies = [first, second];
      when(
        () => profile.fetchProfile(),
      ).thenAnswer((_) => replies.removeAt(0).future);
      final controller = build();

      final older = controller.load();
      final newer = controller.load();
      second.complete(const UserProfileDetails(name: 'Newer'));
      await newer;
      connectivity.markSavedCopy(DateTime.utc(2026, 12, 11, 5, 49));
      first.complete(const UserProfileDetails(name: 'Older'));
      await older;

      expect(controller.name.value, 'Newer');
      expect(controller.offline.value, isFalse);
      expect(controller.state, ProfileEditState.filled);
    });

    test('a stale failure does not replace a newer reply', () async {
      final first = Completer<UserProfileDetails>();
      final second = Completer<UserProfileDetails>();
      final replies = [first, second];
      when(
        () => profile.fetchProfile(),
      ).thenAnswer((_) => replies.removeAt(0).future);
      final controller = build();

      final older = controller.load();
      final newer = controller.load();
      second.complete(filledProfileDetails());
      await newer;
      first.completeError(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/profile',
        ),
      );
      await older;

      expect(controller.state, ProfileEditState.filled);
    });
  });

  test('a save the phone cannot store says so', () async {
    when(() => storage.saveProfile(any())).thenThrow(StateError('full'));
    final controller = await loaded();
    controller.setName('Anshuman');

    await controller.save();

    expect(controller.phoneSaveFailed.value, isTrue);
    expect(controller.isDirty, isTrue);
  });
}
