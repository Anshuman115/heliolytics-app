import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/utils/age.dart';
import 'package:heliolytics/app/data/models/habit_age_week.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/habit_age_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';
import '../../../../support/display_prefs.dart';

Future<HabitAgeController> _load(HabitAgeFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

HabitAgeWeek _weekWithPace(double? pace) =>
    HabitAgeWeek(weekStart: healthDayKey, age: 31, pace: pace);

void _stubQuietReads(HabitAgeFixture fixture) {
  when(() => fixture.notes.fetchDay(any())).thenAnswer(
    (_) async => healthNotes(null, slot: HabitAgeController.noteSlot),
  );
  when(
    () => fixture.profileService.fetchProfile(),
  ).thenAnswer((_) async => const UserProfileDetails());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test(
    'the estimate draws the age, its range, the pace and the habits',
    () async {
      final controller = await _load(HabitAgeFixture.estimate());

      expect(controller.pageState, HabitAgePageState.estimate);
      expect(controller.status.value, LoadStatus.ready);
      expect(controller.age, 31);
      expect(controller.low, 30);
      expect(controller.high, 33);
      expect(controller.pace, 0.8);
      expect(controller.paceWord, HabitAgePace.slower);
      expect(controller.nextUpdate, '2026-12-06');
      expect(controller.habits, hasLength(6));
      expect(controller.habitsTotalYears, closeTo(-2.9, 1e-9));
      expect(controller.missingHabits, isEmpty);
      expect(controller.wornDays!.isComplete, isTrue);
      expect(controller.fullDays!.n, 20);
      expect(controller.sleepNights!.of, 7);
      expect(controller.realAge, 34);
      expect(controller.missingProfileFieldCount, 0);
      expect(controller.note, 'an estimate, not a verdict');
      expect(controller.savedCopyClock, isNull);
      expect(controller.infoOpen.value, isFalse);
    },
  );

  test('the pace word cuts at one year a year', () async {
    final controller = await _load(HabitAgeFixture.estimate());

    controller.habitAge.value = _weekWithPace(0.99);
    expect(controller.paceWord, HabitAgePace.slower);

    controller.habitAge.value = _weekWithPace(1);
    expect(controller.paceWord, HabitAgePace.same);

    controller.habitAge.value = _weekWithPace(1.01);
    expect(controller.paceWord, HabitAgePace.faster);

    controller.habitAge.value = _weekWithPace(null);
    expect(controller.paceWord, isNull);
  });

  test('the building state draws the worn days', () async {
    final controller = await _load(HabitAgeFixture.building());

    expect(controller.pageState, HabitAgePageState.building);
    expect(controller.age, isNull);
    expect(controller.paceWord, isNull);
    expect(controller.wornDays!.n, 18);
    expect(controller.wornDays!.of, 30);
    expect(controller.wornDays!.isComplete, isFalse);
    expect(controller.wornDots, hasLength(30));
    expect(controller.wornDots.where((done) => done), hasLength(18));
    expect(controller.habits, isEmpty);
    expect(controller.habitsTotalYears, 0);
    expect(controller.nextUpdate, '2026-12-06');
    expect(controller.note, 'learning you');
  });

  test(
    'the not enough data state draws the full days and sleep nights',
    () async {
      final controller = await _load(HabitAgeFixture.notEnoughData());

      expect(controller.pageState, HabitAgePageState.notEnoughData);
      expect(controller.age, isNull);
      expect(controller.fullDays!.n, 12);
      expect(controller.fullDays!.of, 20);
      expect(controller.sleepNights!.n, 5);
      expect(controller.sleepNights!.of, 7);
      expect(controller.missingHabits, hasLength(1));
      expect(controller.missingHabits.single.key, 'rhr');
      expect(controller.missingHabits.single.reason, 'More nights');
      expect(controller.note, 'give it a few days');
    },
  );

  test('the needs profile state counts the two missing fields', () async {
    final controller = await _load(HabitAgeFixture.needsProfile());

    expect(controller.pageState, HabitAgePageState.needsProfile);
    expect(controller.missingProfileFieldCount, 2);
    expect(controller.realAge, isNull);
    expect(controller.note, 'two quick adds');
  });

  test('one missing profile field counts one', () async {
    final fixture = HabitAgeFixture.estimate();
    final controller = HabitAgeController(
      dayKey: healthDayKey,
      healthMetrics: fixture.health,
      notes: fixture.notes,
      profile: fixture.profileService,
      connectivity: fixture.connectivity,
    );
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: HabitAgeController.noteSlot),
    );
    when(
      () => fixture.health.fetchHabitAge(any()),
    ).thenAnswer((_) async => fixture.week!);
    when(
      () => fixture.profileService.fetchProfile(),
    ).thenAnswer((_) async => const UserProfileDetails(sex: 'female'));

    await controller.load();

    expect(controller.missingProfileFieldCount, 1);
    expect(controller.realAge, isNull);
  });

  test('a failed request draws the notice', () async {
    final controller = await _load(HabitAgeFixture.failed());

    expect(controller.pageState, HabitAgePageState.failed);
    expect(controller.status.value, LoadStatus.failed);
    expect(controller.habitAge.value, isNull);
  });

  test('a pending request keeps the loading state', () async {
    final controller = HabitAgeFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, HabitAgePageState.loading);
  });

  test('a saved copy draws the offline state with its time', () async {
    final controller = await _load(HabitAgeFixture.offline());

    expect(controller.pageState, HabitAgePageState.offline);
    expect(controller.age, 31);
    expect(controller.note, isNull);
    expect(controller.savedCopyClock, '09:02');
  });

  test('a failed note read leaves the note empty', () async {
    final controller = await _load(HabitAgeFixture.notesFail());

    expect(controller.pageState, HabitAgePageState.estimate);
    expect(controller.note, isNull);
  });

  test('a failed profile read leaves the real age and count unknown', () async {
    final controller = await _load(HabitAgeFixture.profileFail());

    expect(controller.pageState, HabitAgePageState.estimate);
    expect(controller.realAge, isNull);
    expect(controller.missingProfileFieldCount, isNull);
  });

  test('the info sheet opens and closes without leaving the page', () async {
    final controller = await _load(HabitAgeFixture.estimate());

    controller.openInfo();
    expect(controller.infoOpen.value, isTrue);
    expect(controller.pageState, HabitAgePageState.estimate);

    controller.closeInfo();
    expect(controller.infoOpen.value, isFalse);
  });

  test('the week read starts on the Monday of the shown day', () async {
    final fixture = HabitAgeFixture.estimate();
    final controller = await _load(fixture);

    expect(controller.dayKey, healthDayKey);
    verify(() => fixture.health.fetchHabitAge('2026-11-30')).called(2);
  });

  test('a midweek day reads the Monday before it', () async {
    final fixture = HabitAgeFixture.estimate();
    _stubQuietReads(fixture);
    final controller = HabitAgeController(
      dayKey: '2026-12-03',
      healthMetrics: fixture.health,
      notes: fixture.notes,
      profile: fixture.profileService,
      connectivity: fixture.connectivity,
    );

    await controller.load();

    verify(() => fixture.health.fetchHabitAge('2026-11-30')).called(1);
  });

  test('a Sunday week start reads the Sunday before the day', () async {
    await chooseDisplayPrefs(weekStart: 'sunday');
    final fixture = HabitAgeFixture.estimate();
    _stubQuietReads(fixture);
    final controller = HabitAgeController(
      dayKey: '2026-12-03',
      healthMetrics: fixture.health,
      notes: fixture.notes,
      profile: fixture.profileService,
      connectivity: fixture.connectivity,
    );

    await controller.load();

    verify(() => fixture.health.fetchHabitAge('2026-11-29')).called(1);
  });

  test('a late reply is dropped when a newer read started', () async {
    final fixture = HabitAgeFixture.estimate();
    final old = Completer<HabitAgeWeek>();
    final fresh = Completer<HabitAgeWeek>();
    var calls = 0;
    when(() => fixture.health.fetchHabitAge(any())).thenAnswer((_) {
      calls += 1;
      return calls == 1 ? old.future : fresh.future;
    });
    _stubQuietReads(fixture);
    final controller = HabitAgeController(
      dayKey: healthDayKey,
      healthMetrics: fixture.health,
      notes: fixture.notes,
      profile: fixture.profileService,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.load();
    fresh.complete(
      const HabitAgeWeek(weekStart: healthDayKey, age: 31, pace: 0.8),
    );
    await newLoad;
    old.complete(const HabitAgeWeek(weekStart: healthDayKey, age: 60, pace: 3));
    await staleLoad;

    expect(controller.age, 31);
    expect(controller.pace, 0.8);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a late failure leaves the newer read ready', () async {
    final fixture = HabitAgeFixture.estimate();
    final old = Completer<HabitAgeWeek>();
    final fresh = Completer<HabitAgeWeek>();
    var calls = 0;
    when(() => fixture.health.fetchHabitAge(any())).thenAnswer((_) {
      calls += 1;
      return calls == 1 ? old.future : fresh.future;
    });
    _stubQuietReads(fixture);
    final controller = HabitAgeController(
      dayKey: healthDayKey,
      healthMetrics: fixture.health,
      notes: fixture.notes,
      profile: fixture.profileService,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.load();
    fresh.complete(
      const HabitAgeWeek(weekStart: healthDayKey, age: 31, pace: 0.8),
    );
    await newLoad;
    old.completeError(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/habit-age',
      ),
    );
    await staleLoad;

    expect(controller.age, 31);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.pageState, HabitAgePageState.estimate);
  });

  test('the real age counts a birthday today and the day before', () {
    final birthDate = DateTime.utc(1992, 12, 11);

    expect(ageYearsOn(birthDate, '2026-12-11'), 34);
    expect(ageYearsOn(birthDate, '2026-12-10'), 33);
    expect(ageYearsOn(birthDate, '2026-12-12'), 34);
    expect(ageYearsOn(birthDate, '1992-12-10'), isNull);
  });
}
