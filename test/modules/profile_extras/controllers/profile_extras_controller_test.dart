import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/utils/sleep_thresholds.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/modules/profile_extras/controllers/profile_extras_controller.dart';

class _MockProfile extends Mock implements ProfileService {}

const UserProfileDetails _served = UserProfileDetails(
  activityLevel: 'mid',
  onBetaBlockers: false,
  pregnant: false,
  sleepNeedMin: 450,
  sleepNeedSource: 'profile',
);

const UserProfileDetails _unset = UserProfileDetails(sleepNeedSource: 'age');

void main() {
  late _MockProfile profile;
  late ConnectivityState connectivity;

  setUp(() {
    connectivity = ConnectivityState();
    profile = _MockProfile();
    when(() => profile.showingPhoneCopy).thenReturn(false.obs);
    when(() => profile.fetchProfile()).thenAnswer((_) async => _served);
    when(
      () => profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    ).thenAnswer((_) async {});
  });

  ProfileExtrasController newController() =>
      ProfileExtrasController(profile: profile, connectivity: connectivity);

  test('starts in loading while the profile is read', () async {
    final pending = Completer<UserProfileDetails>();
    when(() => profile.fetchProfile()).thenAnswer((_) => pending.future);
    final controller = newController();

    final load = controller.load();

    expect(controller.state, ProfileExtrasState.loading);
    expect(controller.canSave, isFalse);

    pending.complete(_served);
    await load;
    expect(controller.state, ProfileExtrasState.view);
  });

  test('a failed read draws the failed state with no draft', () async {
    when(() => profile.fetchProfile()).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/profile',
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.loadStatus.value, LoadStatus.failed);
    expect(controller.state, ProfileExtrasState.failed);
    expect(controller.isDirty, isFalse);
    expect(controller.canSave, isFalse);
  });

  test('a served profile draws the clean view', () async {
    final controller = newController();

    await controller.load();

    expect(controller.state, ProfileExtrasState.view);
    expect(controller.activityLevel.value, 'mid');
    expect(controller.onBetaBlockers.value, isFalse);
    expect(controller.pregnant.value, isFalse);
    expect(controller.needMin, 450);
    expect(controller.needIsDefault, isFalse);
    expect(controller.hero, ProfileExtrasHero.level);
    expect(controller.isDirty, isFalse);
    expect(controller.canSave, isFalse);
  });

  test('an unset profile draws the not set hero and the age default', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _unset);
    final controller = newController();

    await controller.load();

    expect(controller.hero, ProfileExtrasHero.notSet);
    expect(controller.activityLevel.value, isNull);
    expect(controller.needMin, sleepNeedMinutes);
    expect(controller.needIsDefault, isTrue);
    expect(controller.isDirty, isFalse);
    expect(controller.canSave, isFalse);
  });

  test('a served level outside the five choices reads as no choice', () async {
    when(() => profile.fetchProfile()).thenAnswer(
      (_) async => const UserProfileDetails(activityLevel: 'extreme'),
    );
    final controller = newController();

    await controller.load();

    expect(controller.activityLevel.value, isNull);
    expect(controller.isDirty, isFalse);
  });

  test('choosing a level makes the draft dirty', () async {
    final controller = newController();
    await controller.load();

    controller.selectActivityLevel('high');

    expect(controller.state, ProfileExtrasState.view);
    expect(controller.isDirty, isTrue);
    expect(controller.canSave, isTrue);
  });

  test('an unknown level changes nothing', () async {
    final controller = newController();
    await controller.load();

    controller.selectActivityLevel('extreme');

    expect(controller.activityLevel.value, 'mid');
    expect(controller.isDirty, isFalse);
  });

  test(
    'either switch makes the draft dirty and reverting it cleans it',
    () async {
      final controller = newController();
      await controller.load();

      controller.setBetaBlockers(true);
      expect(controller.isDirty, isTrue);
      controller.setBetaBlockers(false);
      expect(controller.isDirty, isFalse);

      controller.setPregnant(true);
      expect(controller.isDirty, isTrue);
      controller.setPregnant(false);
      expect(controller.isDirty, isFalse);
    },
  );

  test('reverting an edited level cleans the draft', () async {
    final controller = newController();
    await controller.load();

    controller.selectActivityLevel('low');
    expect(controller.isDirty, isTrue);

    controller.selectActivityLevel('mid');

    expect(controller.isDirty, isFalse);
    expect(controller.canSave, isFalse);
  });

  test('pregnant wins the hero over a chosen level', () async {
    final controller = newController();
    await controller.load();

    controller.setPregnant(true);

    expect(controller.hero, ProfileExtrasHero.paused);
  });

  test('without a level and pregnancy the hero stays unset', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _unset);
    final controller = newController();
    await controller.load();

    controller.setPregnant(true);
    expect(controller.hero, ProfileExtrasHero.paused);

    controller.setPregnant(false);
    expect(controller.hero, ProfileExtrasHero.notSet);
  });

  test('the need steps 30 minutes from the shown value', () async {
    final controller = newController();
    await controller.load();

    controller.increaseNeed();
    expect(controller.sleepNeedMin.value, 480);

    controller.decreaseNeed();
    expect(controller.sleepNeedMin.value, 450);
    expect(controller.isDirty, isFalse);

    controller.decreaseNeed();
    expect(controller.sleepNeedMin.value, 420);
    expect(controller.isDirty, isTrue);
  });

  test('the need clamps at the 7 hour and 9 hour ends', () async {
    final controller = newController();
    await controller.load();

    for (var i = 0; i < 4; i++) {
      controller.decreaseNeed();
    }
    expect(controller.sleepNeedMin.value, 420);
    expect(controller.needMin, 420);

    for (var i = 0; i < 8; i++) {
      controller.increaseNeed();
    }
    expect(controller.sleepNeedMin.value, 540);
    expect(controller.needMin, 540);
  });

  test('a need left at the default steps from the default', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _unset);
    final controller = newController();
    await controller.load();

    controller.decreaseNeed();

    expect(controller.sleepNeedMin.value, 450);
    expect(controller.needIsDefault, isFalse);
    expect(controller.isDirty, isTrue);
  });

  test('useDefault hands the need back to the age default', () async {
    final controller = newController();
    await controller.load();

    controller.useDefault();

    expect(controller.sleepNeedMin.value, isNull);
    expect(controller.needIsDefault, isTrue);
    expect(controller.needMin, sleepNeedMinutes);
    expect(controller.isDirty, isTrue);
    expect(controller.canSave, isTrue);
  });

  test('a save sends the four draft fields and reports saved', () async {
    final controller = newController();
    await controller.load();
    controller.selectActivityLevel('high');
    controller.setBetaBlockers(true);
    controller.setPregnant(true);
    controller.increaseNeed();

    await controller.save();

    verify(
      () => profile.submitProfileExtras(
        activityLevel: 'high',
        onBetaBlockers: true,
        pregnant: true,
        sleepNeedMin: 480,
      ),
    ).called(1);
    expect(controller.state, ProfileExtrasState.saved);
    expect(controller.isDirty, isFalse);
    expect(controller.canSave, isFalse);
  });

  test('the saved draft becomes the baseline for the next edit', () async {
    final controller = newController();
    await controller.load();
    controller.selectActivityLevel('high');
    await controller.save();

    expect(controller.state, ProfileExtrasState.saved);

    controller.selectActivityLevel('mid');

    expect(controller.state, ProfileExtrasState.view);
    expect(controller.isDirty, isTrue);
  });

  test('a save in flight draws saving and blocks a second save', () async {
    final pending = Completer<void>();
    when(
      () => profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    ).thenAnswer((_) => pending.future);
    final controller = newController();
    await controller.load();
    controller.selectActivityLevel('high');

    final save = controller.save();

    expect(controller.state, ProfileExtrasState.saving);
    expect(controller.saving, isTrue);
    expect(controller.canSave, isFalse);
    await controller.save();
    verify(
      () => profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    ).called(1);

    pending.complete();
    await save;
    expect(controller.state, ProfileExtrasState.saved);
  });

  test('a clean draft never reaches the server', () async {
    final controller = newController();
    await controller.load();

    await controller.save();

    verifyNever(
      () => profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    );
  });

  test('confirming the activity saves it unchanged', () async {
    final controller = ProfileExtrasController(
      profile: profile,
      connectivity: connectivity,
      confirmingActivity: true,
    );
    await controller.load();

    expect(controller.isDirty, isFalse);
    expect(controller.canSave, isTrue);

    await controller.save();

    verify(
      () => profile.submitProfileExtras(
        activityLevel: 'mid',
        onBetaBlockers: false,
        pregnant: false,
        sleepNeedMin: 450,
      ),
    ).called(1);
  });

  test('confirming with no level chosen keeps Save off', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _unset);
    final controller = ProfileExtrasController(
      profile: profile,
      connectivity: connectivity,
      confirmingActivity: true,
    );
    await controller.load();

    expect(controller.canSave, isFalse);
  });

  test('a failed save keeps the draft and Retry sends it again', () async {
    var attempts = 0;
    when(
      () => profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    ).thenAnswer((_) async {
      attempts++;
      if (attempts == 1) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/profile',
        );
      }
    });
    final controller = newController();
    await controller.load();
    controller.selectActivityLevel('low');

    await controller.save();

    expect(controller.state, ProfileExtrasState.saveFailed);
    expect(controller.activityLevel.value, 'low');
    expect(controller.isDirty, isTrue);
    expect(controller.canSave, isTrue);

    await controller.retry();

    expect(controller.state, ProfileExtrasState.saved);
    expect(attempts, 2);
  });

  test('Retry outside the failed state sends nothing', () async {
    final controller = newController();
    await controller.load();
    controller.selectActivityLevel('low');

    await controller.retry();

    verifyNever(
      () => profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    );
    expect(controller.state, ProfileExtrasState.view);
  });

  test('an edit after a failed save clears the report', () async {
    when(
      () => profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    ).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/profile',
      ),
    );
    final controller = newController();
    await controller.load();
    controller.selectActivityLevel('low');
    await controller.save();
    expect(controller.state, ProfileExtrasState.saveFailed);

    controller.setBetaBlockers(true);

    expect(controller.state, ProfileExtrasState.view);
  });

  test('a reload discards an unsaved draft', () async {
    final controller = newController();
    await controller.load();
    controller.selectActivityLevel('high');

    await controller.load();

    expect(controller.activityLevel.value, 'mid');
    expect(controller.isDirty, isFalse);
  });

  test('an age need stays a default when another field is saved', () async {
    when(() => profile.fetchProfile()).thenAnswer(
      (_) async => const UserProfileDetails(
        activityLevel: 'mid',
        onBetaBlockers: false,
        pregnant: false,
        sleepNeedMin: 450,
        sleepNeedSource: 'age',
      ),
    );
    final controller = newController();
    await controller.load();

    expect(controller.sleepNeedMin.value, isNull);
    expect(controller.needMin, 450);
    expect(controller.needIsDefault, isTrue);

    controller.setBetaBlockers(true);
    await controller.save();

    verify(
      () => profile.submitProfileExtras(
        activityLevel: 'mid',
        onBetaBlockers: true,
        pregnant: false,
        sleepNeedMin: null,
      ),
    ).called(1);
  });

  test('a field edited during the save stays dirty', () async {
    final pending = Completer<void>();
    when(
      () => profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    ).thenAnswer((_) => pending.future);
    final controller = newController();
    await controller.load();
    controller.selectActivityLevel('high');

    final save = controller.save();
    controller.selectActivityLevel('low');
    pending.complete();
    await save;

    verify(
      () => profile.submitProfileExtras(
        activityLevel: 'high',
        onBetaBlockers: false,
        pregnant: false,
        sleepNeedMin: 450,
      ),
    ).called(1);
    expect(controller.activityLevel.value, 'low');
    expect(controller.isDirty, isTrue);
    expect(controller.state, ProfileExtrasState.view);
    expect(controller.canSave, isTrue);
  });

  test('an older load never replaces a newer one', () async {
    final first = Completer<UserProfileDetails>();
    final second = Completer<UserProfileDetails>();
    var calls = 0;
    when(
      () => profile.fetchProfile(),
    ).thenAnswer((_) => (calls++ == 0 ? first : second).future);
    final controller = newController();

    final firstLoad = controller.load();
    final secondLoad = controller.load();

    second.complete(
      const UserProfileDetails(
        activityLevel: 'high',
        sleepNeedMin: 480,
        sleepNeedSource: 'profile',
      ),
    );
    await secondLoad;
    first.complete(_served);
    await firstLoad;

    expect(controller.activityLevel.value, 'high');
    expect(controller.sleepNeedMin.value, 480);
    expect(controller.isDirty, isFalse);
    expect(controller.state, ProfileExtrasState.view);
  });

  test('Retry sends the values the failed write sent', () async {
    final pending = Completer<void>();
    when(
      () => profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    ).thenAnswer((_) => pending.future);
    final controller = newController();
    await controller.load();
    controller.selectActivityLevel('high');

    final save = controller.save();
    controller.setBetaBlockers(true);
    pending.completeError(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/profile',
      ),
    );
    await save;
    expect(controller.state, ProfileExtrasState.saveFailed);

    clearInteractions(profile);
    when(
      () => profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    ).thenAnswer((_) async {});
    await controller.retry();

    verify(
      () => profile.submitProfileExtras(
        activityLevel: 'high',
        onBetaBlockers: false,
        pregnant: false,
        sleepNeedMin: 450,
      ),
    ).called(1);
    expect(controller.onBetaBlockers.value, isTrue);
    expect(controller.isDirty, isTrue);
  });

  group('offline and failed reads', () {
    test('a saved copy loads as offline and blocks Save', () async {
      connectivity.markSavedCopy(DateTime.utc(2026, 12, 11, 5, 49));
      final controller = newController();

      await controller.load();

      expect(controller.loadStatus.value, LoadStatus.ready);
      expect(controller.offline.value, isTrue);
      expect(controller.state, ProfileExtrasState.offline);
      expect(controller.activityLevel.value, 'mid');
      controller.setBetaBlockers(true);
      expect(controller.isDirty, isTrue);
      expect(controller.canSave, isFalse);

      await controller.save();

      verifyNever(
        () => profile.submitProfileExtras(
          activityLevel: any(named: 'activityLevel'),
          onBetaBlockers: any(named: 'onBetaBlockers'),
          pregnant: any(named: 'pregnant'),
          sleepNeedMin: any(named: 'sleepNeedMin'),
        ),
      );
    });

    test('the phone profile is a failed load, not a saved copy', () async {
      when(() => profile.showingPhoneCopy).thenReturn(true.obs);
      connectivity.markPhoneCopy();
      final controller = newController();

      await controller.load();

      expect(controller.loadStatus.value, LoadStatus.failed);
      expect(controller.offline.value, isFalse);
      expect(controller.state, ProfileExtrasState.failed);
      expect(controller.canSave, isFalse);
    });

    test('a read from the server is not offline', () async {
      final controller = newController();

      await controller.load();

      expect(controller.offline.value, isFalse);
      expect(controller.state, ProfileExtrasState.view);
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
      test('${failure.key} is a failed load, never a fallback', () async {
        when(() => profile.fetchProfile()).thenThrow(failure.value);
        final controller = newController();

        await controller.load();

        expect(controller.loadStatus.value, LoadStatus.failed);
        expect(controller.offline.value, isFalse);
        expect(controller.state, ProfileExtrasState.failed);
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
      final controller = newController();
      await controller.load();
      expect(controller.state, ProfileExtrasState.failed);

      when(() => profile.fetchProfile()).thenAnswer((_) async => _served);
      await controller.load();

      expect(controller.state, ProfileExtrasState.view);
      expect(controller.activityLevel.value, 'mid');
    });

    test('Retry from the saved copy loads the served profile', () async {
      connectivity.markSavedCopy(DateTime.utc(2026, 12, 11, 5, 49));
      final controller = newController();
      await controller.load();
      expect(controller.state, ProfileExtrasState.offline);

      when(() => profile.fetchProfile()).thenAnswer((_) async {
        connectivity.markNetworkReply();
        return _unset;
      });
      await controller.load();

      expect(controller.offline.value, isFalse);
      expect(controller.state, ProfileExtrasState.view);
      expect(controller.activityLevel.value, isNull);
    });

    test('a stale reply does not replace a newer one', () async {
      final first = Completer<UserProfileDetails>();
      final second = Completer<UserProfileDetails>();
      final replies = [first, second];
      when(
        () => profile.fetchProfile(),
      ).thenAnswer((_) => replies.removeAt(0).future);
      final controller = newController();

      final older = controller.load();
      final newer = controller.load();
      second.complete(_unset);
      await newer;
      first.complete(_served);
      await older;

      expect(controller.activityLevel.value, isNull);
      expect(controller.offline.value, isFalse);
      expect(controller.state, ProfileExtrasState.view);
    });

    test('a stale failure does not replace a newer reply', () async {
      final first = Completer<UserProfileDetails>();
      final second = Completer<UserProfileDetails>();
      final replies = [first, second];
      when(
        () => profile.fetchProfile(),
      ).thenAnswer((_) => replies.removeAt(0).future);
      final controller = newController();

      final older = controller.load();
      final newer = controller.load();
      second.complete(_served);
      await newer;
      first.completeError(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/profile',
        ),
      );
      await older;

      expect(controller.state, ProfileExtrasState.view);
    });
  });
}
