import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/vo2_max_day.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/vo2_max_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<Vo2MaxController> _load(Vo2MaxFixture fixture) async {
  final controller = fixture.create();
  await controller.load();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test(
    'the value state draws 46.4 in Good with the scale and four runs',
    () async {
      final controller = await _load(Vo2MaxFixture.value());

      expect(controller.pageState, Vo2MaxPageState.value);
      expect(controller.status.value, LoadStatus.ready);
      expect(controller.value, 46.4);
      expect(controller.unit, 'ml/kg/min');
      expect(controller.band?.label, 'Good');
      expect(controller.bandIndex, 2);
      expect(controller.bands, hasLength(5));
      expect(controller.scaleCaption, 'FOR MEN 30–39');
      expect(controller.fitnessAgeYears, 34);
      expect(controller.runsCount, 4);
      expect(controller.sources.first.sportName, 'Run');
      expect(controller.totals30, hasLength(30));
      expect(
        controller.totals30[27].classification,
        Vo2MaxDayWeight.newEstimate,
      );
      expect(controller.totals30.last.classification, Vo2MaxDayWeight.carried);
      expect(controller.totals30.first.classification, Vo2MaxDayWeight.carried);
      expect(controller.note, 'good for your age');
      expect(controller.savedCopyClock, isNull);
    },
  );

  test('the band index follows the served band label into the scale', () async {
    final controller = await _load(Vo2MaxFixture.value());

    controller.vo2Max.value = const Vo2MaxDay(
      dayKey: healthDayKey,
      value: 52,
      band: Vo2MaxBand(label: 'Top', low: 51),
      scale: Vo2MaxScale(caption: 'FOR MEN 30–39'),
    );
    expect(controller.bandIndex, isNull);

    controller.vo2Max.value = Vo2MaxDay(
      dayKey: healthDayKey,
      value: 52,
      band: const Vo2MaxBand(label: 'Top', low: 51),
      scale: Vo2MaxScale(caption: 'FOR MEN 30–39', bands: healthVo2Bands()),
    );
    expect(controller.bandIndex, 4);

    controller.vo2Max.value = const Vo2MaxDay(dayKey: healthDayKey, value: 52);
    expect(controller.bandIndex, isNull);
  });

  test('the source sheet opens over the value and closes back', () async {
    final controller = await _load(Vo2MaxFixture.value());

    expect(controller.pageState, Vo2MaxPageState.value);
    expect(controller.sourceSheetOpen.value, isFalse);

    controller.openSourceSheet();
    expect(controller.sourceSheetOpen.value, isTrue);
    expect(controller.pageState, Vo2MaxPageState.value);

    controller.closeSourceSheet();
    expect(controller.sourceSheetOpen.value, isFalse);

    controller.toggleSourceSheet();
    expect(controller.sourceSheetOpen.value, isTrue);
    expect(controller.sources, hasLength(4));

    controller.toggleSourceSheet();
    expect(controller.sourceSheetOpen.value, isFalse);
  });

  test('the source sheet stays closed with no sources', () async {
    final controller = await _load(Vo2MaxFixture.noEstimate());

    controller.openSourceSheet();
    expect(controller.sourceSheetOpen.value, isFalse);

    controller.toggleSourceSheet();
    expect(controller.sourceSheetOpen.value, isFalse);
  });

  test('a day with no estimate keeps the scale and drops the value', () async {
    final controller = await _load(Vo2MaxFixture.noEstimate());

    expect(controller.pageState, Vo2MaxPageState.noEstimate);
    expect(controller.value, isNull);
    expect(controller.hasValue, isFalse);
    expect(controller.noEstimate, isTrue);
    expect(controller.band, isNull);
    expect(controller.bandIndex, isNull);
    expect(controller.scaleCaption, 'FOR MEN 30–39');
    expect(controller.bands, hasLength(5));
    expect(controller.runsCount, 0);
    expect(controller.totals30, isEmpty);
    expect(controller.note, 'one run will do');

    controller.profile.value = healthProfile(withBirthDate: false);
    expect(controller.pageState, Vo2MaxPageState.noEstimate);
  });

  test(
    'a profile the server cannot place draws the needs-profile state',
    () async {
      final controller = await _load(Vo2MaxFixture.needsProfile());

      expect(controller.pageState, Vo2MaxPageState.needsProfile);
      expect(controller.needsProfile, isTrue);
      expect(controller.value, 46.4);
      expect(controller.band, isNull);
      expect(controller.bands, isEmpty);
      expect(controller.missingProfileFields, [Vo2ProfileField.birthDate]);

      controller.profile.value = healthProfile();
      expect(controller.pageState, Vo2MaxPageState.needsProfile);
      expect(controller.missingProfileFields, isEmpty);
    },
  );

  test('needs profile still opens the sources over the banner', () async {
    final controller = await _load(Vo2MaxFixture.needsProfile());

    expect(controller.pageState, Vo2MaxPageState.needsProfile);

    controller.openSourceSheet();
    expect(controller.sourceSheetOpen.value, isTrue);
    expect(controller.pageState, Vo2MaxPageState.needsProfile);

    controller.closeSourceSheet();
    expect(controller.pageState, Vo2MaxPageState.needsProfile);
    expect(controller.needsProfile, isTrue);
  });

  test('an incomplete profile lists its missing fields', () async {
    final controller = await _load(Vo2MaxFixture.profileMissing());

    expect(controller.pageState, Vo2MaxPageState.value);
    expect(controller.missingProfileFields, [Vo2ProfileField.birthDate]);
    expect(controller.value, 46.4);
    expect(controller.bandIndex, 2);

    controller.profile.value = healthProfile(
      withBirthDate: false,
      withSex: false,
    );
    expect(controller.missingProfileFields, [
      Vo2ProfileField.birthDate,
      Vo2ProfileField.sex,
    ]);

    controller.profile.value = healthProfile();
    expect(controller.missingProfileFields, isEmpty);
    expect(controller.pageState, Vo2MaxPageState.value);
  });

  test('a failed profile read leaves the server reason to decide', () async {
    final controller = await _load(Vo2MaxFixture.profileFail());

    expect(controller.pageState, Vo2MaxPageState.value);
    expect(controller.profile.value, isNull);
    expect(controller.missingProfileFields, isEmpty);
    expect(controller.bandIndex, 2);
  });

  test('the saved copy draws the offline state with its sync time', () async {
    final controller = await _load(Vo2MaxFixture.offline());

    expect(controller.pageState, Vo2MaxPageState.offline);
    expect(controller.savedCopyClock, '09:40');
    expect(controller.value, 46.4);
    expect(controller.note, isNull);
  });

  test('a failed note read leaves the note null and the page loaded', () async {
    final controller = await _load(Vo2MaxFixture.notesFail());

    expect(controller.pageState, Vo2MaxPageState.value);
    expect(controller.note, isNull);
  });

  test('a failed request draws the failed state', () async {
    final controller = await _load(Vo2MaxFixture.failed());

    expect(controller.pageState, Vo2MaxPageState.failed);
    expect(controller.status.value, LoadStatus.failed);
    expect(controller.value, isNull);
  });

  test('a pending request draws the loading state', () async {
    final controller = Vo2MaxFixture.loading().create();

    expect(controller.pageState, Vo2MaxPageState.loading);
    expect(controller.status.value, LoadStatus.loading);
  });

  test('retry sends the same reads again', () async {
    final fixture = Vo2MaxFixture.value();
    final controller = await _load(fixture);
    expect(controller.pageState, Vo2MaxPageState.value);
    var days = 0;
    var profiles = 0;
    var noteReads = 0;
    when(() => fixture.health.fetchVo2Max(any())).thenAnswer((_) async {
      days++;
      return healthVo2Max();
    });
    when(() => fixture.profileService.fetchProfile()).thenAnswer((_) async {
      profiles++;
      return healthProfile();
    });
    when(() => fixture.notes.fetchDay(any())).thenAnswer((_) async {
      noteReads++;
      return healthNotes('good for your age', slot: Vo2MaxController.noteSlot);
    });

    controller.retry();
    await Future<void>.delayed(Duration.zero);

    expect((days, profiles, noteReads), (1, 1, 1));
  });

  test('a slow earlier day does not replace a newer one', () async {
    final health = MockHealthMetricsService();
    final notes = MockNotesService();
    final profileService = MockProfileService();
    when(() => notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: Vo2MaxController.noteSlot),
    );
    when(() => profileService.fetchProfile())
        .thenAnswer((_) async => healthProfile());
    final slow = Completer<Vo2MaxDay>();
    when(() => health.fetchVo2Max('2026-11-29')).thenAnswer((_) => slow.future);
    when(() => health.fetchVo2Max(healthDayKey))
        .thenAnswer((_) async => healthVo2Max());
    final controller = Vo2MaxController(
      dayKey: '2026-11-29',
      healthMetrics: health,
      notes: notes,
      profile: profileService,
      connectivity: ConnectivityState(),
    );

    final earlier = controller.load();
    await controller.setDay(healthDayKey);
    slow.complete(healthVo2Max(value: 40));
    await earlier;

    expect(controller.dayKey.value, healthDayKey);
    expect(controller.value, 46.4);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('moving the day closes the source sheet', () async {
    final controller = await _load(Vo2MaxFixture.value());

    controller.openSourceSheet();
    expect(controller.sourceSheetOpen.value, isTrue);

    await controller.setDay('2026-11-29');

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.sourceSheetOpen.value, isFalse);
    expect(controller.pageState, Vo2MaxPageState.value);
  });

  test('a not-configured reply draws the failed state', () async {
    final fixture = Vo2MaxFixture.value();
    final controller = fixture.create();
    when(() => fixture.health.fetchVo2Max(any())).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.notConfigured,
        path: '/api/vo2max',
      ),
    );
    await controller.load();

    expect(controller.status.value, LoadStatus.notConfigured);
    expect(controller.pageState, Vo2MaxPageState.failed);
  });
}
