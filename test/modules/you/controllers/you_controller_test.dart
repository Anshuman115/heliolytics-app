import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/band_alerts_runtime.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/you/controllers/you_controller.dart';

import '../you_test_support.dart';

void main() {
  group('page states', () {
    test('the first paint is recordsLoading', () {
      expect(
        YouFixture.recordsLoading().build().pageState,
        YouPageState.recordsLoading,
      );
    });

    test('a slow earlier load does not overwrite a newer one', () async {
      final fixture = YouFixture();
      final controller = fixture.build();
      final slowProfile = Completer<UserProfileDetails>();
      when(
        () => fixture.mocks.profile.fetchProfile(),
      ).thenAnswer((_) => slowProfile.future);

      final firstLoad = controller.load();
      await pumpEventQueue();

      when(
        () => fixture.mocks.profile.fetchProfile(),
      ).thenAnswer((_) async => const UserProfileDetails(name: 'Newer'));
      await controller.load();
      expect(controller.profile.value?.name, 'Newer');

      slowProfile.complete(const UserProfileDetails(name: 'Older'));
      await firstLoad;

      expect(controller.profile.value?.name, 'Newer');
    });

    test('a failed records run is recordsError', () async {
      final controller = YouFixture.recordsError().build();

      await controller.load();

      expect(controller.recordsStatus.value, LoadStatus.failed);
      expect(controller.pageState, YouPageState.recordsError);
    });

    test('a missing permission or target is bandSetup', () async {
      final controller = YouFixture.bandSetup().build();

      await controller.load();

      expect(controller.bandAlertsStatus, YouBandAlertsStatus.setupRequired);
      expect(controller.pageState, YouPageState.bandSetup);
    });

    test('a profile without a name is profileEmpty', () async {
      final controller = YouFixture.profileEmpty().build();

      await controller.load();

      expect(controller.profileEmpty, isTrue);
      expect(controller.pageState, YouPageState.profileEmpty);
    });

    test('fewer than three record days is noRecords', () async {
      final controller = YouFixture.noRecords().build();

      await controller.load();

      expect(controller.recordDaysWithValues, YouController.recordMinDays - 1);
      expect(controller.hasRecords, isFalse);
      expect(controller.pageState, YouPageState.noRecords);
    });

    test('three record days fill the records card', () async {
      final controller = YouFixture(days: youThreeRecordDays()).build();

      await controller.load();

      expect(controller.recordDaysWithValues, YouController.recordMinDays);
      expect(controller.hasRecords, isTrue);
      expect(controller.pageState, YouPageState.bandForwarding);
    });

    test('an empty window with no scores is scoresMissing', () async {
      final controller = YouFixture(days: const []).build();

      await controller.load();

      expect(controller.hasRecords, isFalse);
      expect(controller.pageState, YouPageState.scoresMissing);
    });

    test('no scores for today is scoresMissing', () async {
      final controller = YouFixture.scoresMissing().build();

      await controller.load();

      expect(controller.hasScores, isFalse);
      expect(controller.hasRecords, isTrue);
      expect(controller.pageState, YouPageState.scoresMissing);
    });

    test('today absent from the served days is scoresMissing', () async {
      final controller = YouFixture(
        days: [
          for (final day in youFullDays())
            if (day.dayKey != youTodayKey) day,
        ],
      ).build();

      await controller.load();

      expect(controller.today.value, isNull);
      expect(controller.pageState, YouPageState.scoresMissing);
    });

    test('no auth key on the phone is keyMissing', () async {
      final controller = YouFixture.keyMissing().build();

      await controller.load();

      expect(controller.authKeySaved.value, isFalse);
      expect(controller.pageState, YouPageState.keyMissing);
    });

    test('alerts on with the strap away is bandDisconnected', () async {
      final controller = YouFixture.bandDisconnected().build();

      await controller.load();

      expect(controller.bandAlertsStatus, YouBandAlertsStatus.disconnected);
      expect(controller.pageState, YouPageState.bandDisconnected);
    });

    test('alerts off with every gate open is bandOff', () async {
      final controller = YouFixture.bandOff().build();

      await controller.load();

      expect(controller.bandAlertsStatus, YouBandAlertsStatus.off);
      expect(controller.pageState, YouPageState.bandOff);
    });

    test('alerts forwarding is bandForwarding', () async {
      final controller = YouFixture.bandForwarding().build();

      await controller.load();

      expect(controller.bandAlertsStatus, YouBandAlertsStatus.forwarding);
      expect(controller.pageState, YouPageState.bandForwarding);
    });

    test('a full page before alerts report is loaded', () async {
      final controller = YouFixture(band: const BandAlertsState()).build();

      await controller.load();

      expect(controller.bandAlertsStatus, YouBandAlertsStatus.unknown);
      expect(controller.pageState, YouPageState.loaded);
    });
  });

  group('band alerts row', () {
    test('a link being made is connecting', () async {
      final controller = YouFixture(
        band: youAlertsAwayState,
        session: const BandSessionSnapshot(linkState: BandLinkState.connecting),
      ).build();

      await controller.load();

      expect(controller.bandAlertsStatus, YouBandAlertsStatus.connecting);
    });

    test('a connect phase alone is connecting', () async {
      final controller = YouFixture(
        band: youAlertsAwayState,
        phase: BandConnectPhase.authenticating,
      ).build();

      await controller.load();

      expect(controller.bandAlertsStatus, YouBandAlertsStatus.connecting);
    });

    test('alerts paused for a sync are not disconnected', () async {
      final controller = YouFixture(
        band: const BandAlertsState(
          config: youAlertsOn,
          readiness: youAlertsGatesOpen,
          runtime: BandAlertsRuntime.busy,
          isLoading: false,
        ),
      ).build();

      await controller.load();

      expect(controller.bandAlertsStatus, YouBandAlertsStatus.paused);
    });
  });

  group('records', () {
    test('reads the 30 days ending today', () async {
      final fixture = YouFixture.loaded();

      await fixture.build().load();

      verify(
        () => fixture.mocks.metrics.fetchRange(
          from: '2026-11-12',
          to: youTodayKey,
        ),
      ).called(1);
    });

    test('best sleep is the most sleep minutes and its score', () async {
      final controller = YouFixture.loaded().build();

      await controller.load();

      expect(controller.bestSleepDay?.dayKey, '2026-11-20');
      expect(controller.bestSleepMins, 532);
      expect(controller.bestSleepScore, 86);
    });

    test('a sleep tie goes to the newest day', () async {
      final controller = YouFixture(
        days: [
          youDay('2026-12-09', sleepMins: 480, sleepScore: 70),
          youDay('2026-12-11', sleepMins: 480, sleepScore: 80),
        ],
      ).build();

      await controller.load();

      expect(controller.bestSleepDay?.dayKey, '2026-12-11');
      expect(controller.bestSleepScore, 80);
    });

    test('recovery is the highest readiness and its day', () async {
      final controller = YouFixture.loaded().build();

      await controller.load();

      expect(controller.peakRecovery, 91);
      expect(controller.peakRecoveryDay?.dayKey, '2026-11-28');
    });

    test('a readiness tie goes to the newest day', () async {
      final controller = YouFixture(
        days: [
          youDay('2026-12-09', readiness: 80),
          youDay('2026-12-11', readiness: 80),
        ],
      ).build();

      await controller.load();

      expect(controller.peakRecoveryDay?.dayKey, '2026-12-11');
    });

    test('max load is the highest training load and its day', () async {
      final controller = YouFixture.loaded().build();

      await controller.load();

      expect(controller.maxLoad, 18.6);
      expect(controller.maxLoadDay?.dayKey, '2026-11-21');
    });

    test('a load tie goes to the newest day', () async {
      final controller = YouFixture(
        days: [
          youDay('2026-12-09', trainingLoad: 9.4),
          youDay('2026-12-11', trainingLoad: 9.4),
        ],
      ).build();

      await controller.load();

      expect(controller.maxLoadDay?.dayKey, '2026-12-11');
    });

    test(
      'active days count a workout or an auto activity, never neither',
      () async {
        final controller = YouFixture(
          days: [
            youDay('2026-12-08', workoutCount: 2),
            youDay('2026-12-09', autoActivityCount: 1),
            youDay('2026-12-10', workoutCount: 1, autoActivityCount: 1),
            youDay('2026-12-11'),
          ],
        ).build();

        await controller.load();

        expect(controller.activeDays, 3);
      },
    );

    test('the loaded 30 days hold 24 active days and 271k steps', () async {
      final controller = YouFixture.loaded().build();

      await controller.load();

      expect(controller.days, hasLength(YouController.recordDays));
      expect(controller.activeDays, 24);
      expect(controller.totalSteps, 271000);
    });

    test('steps add every served day and skip the null ones', () async {
      final controller = YouFixture(
        days: [
          youDay('2026-12-10', steps: 1200),
          youDay('2026-12-11', steps: 300),
          youDay('2026-12-09'),
        ],
      ).build();

      await controller.load();

      expect(controller.totalSteps, 1500);
    });

    test('each card value makes a record day, once', () async {
      final controller = YouFixture(
        days: [
          youDay('2026-12-08', steps: 120),
          youDay('2026-12-09', readiness: 70),
          youDay('2026-12-10', trainingLoad: 4.2, workoutCount: 1),
          youDay(youTodayKey, readiness: 78, sleepScore: 86),
        ],
      ).build();

      await controller.load();

      expect(controller.recordDaysWithValues, 4);
      expect(controller.hasRecords, isTrue);
    });

    test('today carries the served scores', () async {
      final controller = YouFixture.loaded().build();

      await controller.load();

      expect(controller.today.value?.dayKey, youTodayKey);
      expect(controller.todayRecovery, 78);
      expect(controller.todaySleepScore, 86);
    });
  });

  group('profile', () {
    test('age counts whole years to today', () async {
      final controller = YouFixture.loaded().build();

      await controller.load();

      expect(controller.name, 'Anshu Tripathy');
      expect(controller.age, 34);
      expect(controller.heightCm, 178);
      expect(controller.weightKg, 72);
    });

    test('a birthday today counts the year', () async {
      final controller = YouFixture(
        profile: UserProfileDetails(
          name: 'Anshu',
          birthDate: DateTime.utc(2000, 12, 11),
        ),
      ).build();

      await controller.load();

      expect(controller.age, 26);
    });

    test('a birthday tomorrow waits for the year', () async {
      final controller = YouFixture(
        profile: UserProfileDetails(
          name: 'Anshu',
          birthDate: DateTime.utc(2000, 12, 12),
        ),
      ).build();

      await controller.load();

      expect(controller.age, 25);
    });

    test('no birth date leaves the age null', () async {
      final controller = YouFixture(
        profile: const UserProfileDetails(name: 'Anshu'),
      ).build();

      await controller.load();

      expect(controller.age, isNull);
      expect(controller.profileEmpty, isFalse);
    });
  });

  group('baselines', () {
    test('the four usual bands come from the served signals', () async {
      final controller = YouFixture.loaded().build();

      await controller.load();

      expect(controller.hrvBaseline?.low, 38);
      expect(controller.hrvBaseline?.high, 48);
      expect(controller.rhrBaseline?.low, 53);
      expect(controller.rhrBaseline?.high, 58);
      expect(controller.breathBaseline?.low, 13.6);
      expect(controller.breathBaseline?.high, 15);
      expect(controller.tempBaseline?.low, -0.3);
      expect(controller.tempBaseline?.high, 0.3);
    });
  });

  group('strap card', () {
    test(
      'the last four MAC digits, the name, the battery and the sync time',
      () async {
        final controller = YouFixture.loaded().build();

        await controller.load();

        expect(controller.strapName.value, 'Helio strap');
        expect(controller.strapSuffix.value, 'A3F2');
        expect(controller.batteryPercent.value, 84);
        expect(controller.syncedAt.value, DateTime.utc(2026, 12, 11, 5, 49));
      },
    );

    test('the battery follows the strap, and a failed upload does not move the '
        'last sync', () async {
      final fixture = YouFixture.loaded();
      final controller = fixture.build()..onInit();
      addTearDown(controller.onClose);
      when(
        () => fixture.mocks.auth.readLastFetchAt(),
      ).thenAnswer((_) async => DateTime.utc(2026, 12, 11, 9));
      await pumpEventQueue();

      fixture.batteryStatus.value = const StrapBatteryStatus(
        flags: 0,
        level: 12,
      );
      await pumpEventQueue();
      fixture.run.value = const SyncRunSnapshot(
        outcome: SyncFailed('Server busy', hasPendingUpload: true),
      );
      await pumpEventQueue();

      expect(controller.batteryPercent.value, 12);
      expect(controller.syncedAt.value, DateTime.utc(2026, 12, 11, 5, 49));
    });

    test('alerts never turned on ask for no setup', () async {
      final controller = YouFixture(
        band: const BandAlertsState(
          config: youAlertsOff,
          readiness: youAlertsGatesClosed,
          runtime: BandAlertsRuntime.off,
          isLoading: false,
        ),
      ).build();

      await controller.load();

      expect(controller.bandAlertsStatus, YouBandAlertsStatus.off);
      expect(controller.pageState, isNot(YouPageState.bandSetup));
    });

    test('a failing phone store leaves the strap values null', () async {
      final controller = YouFixture(deviceFails: true).build();

      await controller.load();

      expect(controller.strapName.value, isNull);
      expect(controller.strapSuffix.value, isNull);
      expect(controller.batteryPercent.value, isNull);
      expect(controller.authKeySaved.value, isNull);
      expect(controller.pageState, YouPageState.bandForwarding);
    });
  });

  group('load failures', () {
    test('a records failure keeps the profile, bands and notes', () async {
      final controller = YouFixture.recordsError().build();

      await controller.load();

      expect(controller.recordsStatus.value, LoadStatus.failed);
      expect(controller.days, isEmpty);
      expect(controller.today.value, isNull);
      expect(controller.profile.value, isNotNull);
      expect(controller.normal.value, isNotNull);
      expect(controller.dayNotes.value, isNotNull);
    });

    test('a profile failure replaces only the profile card', () async {
      final controller = YouFixture(profileFails: true).build();

      await controller.load();

      expect(controller.profile.value, isNull);
      expect(controller.profileStatus.value, LoadStatus.failed);
      expect(controller.profileFailed, isTrue);
      expect(controller.pageState, YouPageState.profileFailed);
      expect(controller.days, hasLength(YouController.recordDays));
      expect(controller.hrvBaseline, isNotNull);
    });

    test(
      'a baselines failure leaves the bands null and the page loaded',
      () async {
        final controller = YouFixture(normalFails: true).build();

        await controller.load();

        expect(controller.normal.value, isNull);
        expect(controller.hrvBaseline, isNull);
        expect(controller.pageState, YouPageState.bandForwarding);
      },
    );

    test('a notes failure leaves the notes null and the page loaded', () async {
      final controller = YouFixture(notesFails: true).build();

      await controller.load();

      expect(controller.dayNotes.value, isNull);
      expect(controller.recordsStatus.value, LoadStatus.ready);
      expect(controller.pageState, YouPageState.bandForwarding);
    });

    test('fetch reads notes for today', () async {
      final fixture = YouFixture.loaded();

      await fixture.build().load();

      verify(() => fixture.mocks.notes.fetchDay(youTodayKey)).called(1);
    });

    test('one Retry reads every failed part and nothing else', () async {
      final fixture = YouFixture.recordsError();
      final controller = fixture.build();
      when(
        () => fixture.mocks.profile.fetchProfile(),
      ).thenThrow(StateError('server away'));
      await controller.load();
      expect(controller.pageState, YouPageState.recordsError);
      expect(controller.profileStatus.value, LoadStatus.failed);

      when(
        () => fixture.mocks.metrics.fetchRange(
          from: '2026-11-12',
          to: youTodayKey,
        ),
      ).thenAnswer((_) async => youFullDays());
      when(
        () => fixture.mocks.profile.fetchProfile(),
      ).thenAnswer((_) async => youProfileDetails());

      await controller.retryFailed();
      await controller.retryFailed();

      verify(() => fixture.mocks.profile.fetchProfile()).called(2);
      verify(() => fixture.mocks.notes.fetchDay(youTodayKey)).called(1);
      expect(controller.profileStatus.value, LoadStatus.ready);
      expect(controller.recordsStatus.value, LoadStatus.ready);
      expect(controller.days, hasLength(YouController.recordDays));
      expect(controller.pageState, YouPageState.bandForwarding);
    });
  });

  group('offline and failed profile', () {
    test('saved copies load as offline', () async {
      final controller = YouFixture.offline().build();

      await controller.load();

      expect(controller.offline.value, isTrue);
      expect(controller.pageState, YouPageState.offline);
      expect(controller.profile.value?.name, 'Anshu Tripathy');
      expect(controller.profileFailed, isFalse);
    });

    test('reads from the server are not offline', () async {
      final controller = YouFixture.loaded().build();

      await controller.load();

      expect(controller.offline.value, isFalse);
      expect(controller.pageState, YouPageState.bandForwarding);
    });

    for (final failure in <String, ApiFailureType>{
      'a server error': ApiFailureType.serverError,
      'a 404': ApiFailureType.notFound,
      'a 405': ApiFailureType.clientError,
    }.entries) {
      test('${failure.key} on the profile is a failed profile card', () async {
        final controller = YouFixture(
          profileFails: true,
          profileFailure: failure.value,
        ).build();

        await controller.load();

        expect(controller.profileStatus.value, LoadStatus.failed);
        expect(controller.pageState, YouPageState.profileFailed);
      });
    }

    test(
      'a network failure with no saved copy is a failed profile card',
      () async {
        final fixture = YouFixture();
        final controller = fixture.build();
        when(() => fixture.mocks.profile.fetchProfile()).thenThrow(
          DioException.connectionError(
            requestOptions: RequestOptions(path: '/api/profile'),
            reason: 'offline',
          ),
        );

        await controller.load();

        expect(controller.profileStatus.value, LoadStatus.failed);
        expect(controller.offline.value, isFalse);
        expect(controller.pageState, YouPageState.profileFailed);
      },
    );

    test('Try again reads only the profile', () async {
      final fixture = YouFixture(profileFails: true);
      final controller = fixture.build();
      await controller.load();
      expect(controller.pageState, YouPageState.profileFailed);

      when(
        () => fixture.mocks.profile.fetchProfile(),
      ).thenAnswer((_) async => youProfileDetails());
      await controller.retryProfile();

      expect(controller.profileStatus.value, LoadStatus.ready);
      expect(controller.profile.value?.name, 'Anshu Tripathy');
      expect(controller.pageState, YouPageState.bandForwarding);
      verify(() => fixture.mocks.notes.fetchDay(youTodayKey)).called(1);
    });

    test('Retry from saved copies loads the served page', () async {
      final fixture = YouFixture.offline();
      final controller = fixture.build();
      await controller.load();
      expect(controller.pageState, YouPageState.offline);

      fixture.connectivity.markNetworkReply();
      await controller.load();

      expect(controller.offline.value, isFalse);
      expect(controller.pageState, YouPageState.bandForwarding);
    });

    test('a stale Try again does not replace a newer reply', () async {
      final fixture = YouFixture(profileFails: true);
      final controller = fixture.build();
      await controller.load();
      final older = Completer<UserProfileDetails>();
      final newer = Completer<UserProfileDetails>();
      final replies = [older, newer];
      when(
        () => fixture.mocks.profile.fetchProfile(),
      ).thenAnswer((_) => replies.removeAt(0).future);

      final first = controller.retryProfile();
      final second = controller.retryProfile();
      newer.complete(const UserProfileDetails(name: 'Newer'));
      await second;
      older.complete(const UserProfileDetails(name: 'Older'));
      await first;

      expect(controller.profile.value?.name, 'Newer');
      expect(controller.profileStatus.value, LoadStatus.ready);
    });

    test('a stale failure does not replace a newer profile', () async {
      final fixture = YouFixture();
      final controller = fixture.build();
      await controller.load();
      final older = Completer<UserProfileDetails>();
      final newer = Completer<UserProfileDetails>();
      final replies = [older, newer];
      when(
        () => fixture.mocks.profile.fetchProfile(),
      ).thenAnswer((_) => replies.removeAt(0).future);

      final first = controller.retryProfile();
      final second = controller.retryProfile();
      newer.complete(const UserProfileDetails(name: 'Newer'));
      await second;
      older.completeError(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/profile',
        ),
      );
      await first;

      expect(controller.profile.value?.name, 'Newer');
      expect(controller.profileFailed, isFalse);
    });
  });

  group('sync runs', () {
    final syncedAt = DateTime.utc(2026, 12, 16, 13, 17, 43);

    test(
      'an accepted upload reloads the scores, the battery and the sync time',
      () async {
        final fixture = YouFixture.scoresMissing();
        final controller = fixture.build()..onInit();
        addTearDown(controller.onClose);
        await pumpEventQueue();
        expect(controller.hasScores, isFalse);
        expect(controller.batteryPercent.value, 84);

        when(
          () => fixture.mocks.metrics.fetchRange(
            from: any(named: 'from'),
            to: youTodayKey,
          ),
        ).thenAnswer((_) async => youFullDays());
        when(
          () => fixture.mocks.auth.readBattery(),
        ).thenAnswer((_) async => 28);
        fixture.lastSyncDone.value = syncedAt;
        fixture.run.value = const SyncRunSnapshot(outcome: SyncAccepted());
        await pumpEventQueue();

        expect(controller.todayRecovery, 78);
        expect(controller.todaySleepScore, 86);
        expect(controller.batteryPercent.value, 28);
        expect(controller.syncedAt.value, syncedAt);
      },
    );

    test(
      'a run with nothing new re-reads only the strap row, so the page keeps '
      'its data',
      () async {
        final fixture = YouFixture.loaded();
        final controller = fixture.build()..onInit();
        addTearDown(controller.onClose);
        await pumpEventQueue();

        when(
          () => fixture.mocks.auth.readBattery(),
        ).thenAnswer((_) async => 28);
        fixture.lastSyncDone.value = syncedAt;
        fixture.run.value = const SyncRunSnapshot(outcome: SyncNothingNew());
        await pumpEventQueue();

        expect(controller.batteryPercent.value, 28);
        expect(controller.syncedAt.value, syncedAt);
        expect(controller.recordsStatus.value, LoadStatus.ready);
        expect(controller.days, isNotEmpty);
        verify(
          () => fixture.mocks.metrics.fetchRange(
            from: any(named: 'from'),
            to: youTodayKey,
          ),
        ).called(1);
      },
    );

    test('a run that is still going reads nothing again', () async {
      final fixture = YouFixture.loaded();
      final controller = fixture.build()..onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();

      fixture.run.value = SyncRunSnapshot(
        phase: SyncPhase.uploading,
        progressPct: 90,
        startedAt: syncedAt,
      );
      await pumpEventQueue();

      verify(
        () => fixture.mocks.metrics.fetchRange(
          from: any(named: 'from'),
          to: youTodayKey,
        ),
      ).called(1);
      verify(() => fixture.mocks.auth.readBattery()).called(1);
    });
  });

  group('day rollover', () {
    test('the records move to the new day at midnight', () async {
      final fixture = YouFixture.loaded();
      final controller = fixture.build()..onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();

      fixture.clock = DateTime.utc(2026, 12, 12);
      fixture.dayKeyService.refresh();
      await pumpEventQueue();

      expect(controller.todayKey, '2026-12-12');
      verify(
        () => fixture.mocks.metrics.fetchRange(
          from: '2026-11-13',
          to: '2026-12-12',
        ),
      ).called(1);
    });

    test('a refresh on the same day reads nothing again', () async {
      final fixture = YouFixture.loaded();
      final controller = fixture.build()..onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();

      fixture.dayKeyService.refresh();
      await pumpEventQueue();

      verify(
        () => fixture.mocks.metrics.fetchRange(
          from: any(named: 'from'),
          to: youTodayKey,
        ),
      ).called(1);
    });
  });
}
