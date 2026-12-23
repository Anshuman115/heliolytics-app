import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/modules/hr_zones/controllers/hr_zones_controller.dart';

import '../hr_zones_test_support.dart';

void main() {
  group('load', () {
    test('a resolved profile shows the five zones', () async {
      final screen = HrZonesScreen();
      await screen.controller.load();

      expect(screen.controller.pageState, HrZonesPageState.fiveZones);
      expect(screen.controller.profile.value?.maxHr, 186);
      expect(screen.controller.customZones, isFalse);
    });

    test('a failed read shows the load error state', () async {
      final screen = HrZonesScreen(fails: true);
      await screen.controller.load();

      expect(screen.controller.pageState, HrZonesPageState.loadError);
      expect(screen.controller.profile.value, isNull);
    });

    test('a pending read stays loading until it answers', () async {
      final screen = HrZonesScreen(pending: true);
      final loading = screen.controller.load();
      await Future<void>.delayed(Duration.zero);

      expect(screen.controller.pageState, HrZonesPageState.loading);

      screen.resolveCompleter!.complete(openPencilHrZones);
      await loading;
      expect(screen.controller.pageState, HrZonesPageState.fiveZones);
    });
  });

  group('edge sheet', () {
    test('opens on the saved edges and closes without saving', () async {
      final screen = HrZonesScreen();
      await screen.controller.load();

      screen.controller.openEdgeSheet(3);

      expect(screen.controller.pageState, HrZonesPageState.editingEdge);
      expect(screen.controller.draftStartBpm, 131);
      expect(screen.controller.draftEndBpm, 148);

      screen.controller.stepStartsAt(1);
      screen.controller.closeEdgeSheet();

      expect(screen.controller.pageState, HrZonesPageState.fiveZones);
      expect(screen.controller.draftStartBpm, isNull);
      expect(screen.saves, isEmpty);
    });

    test('keeps neighbours at least 2 bpm apart', () async {
      final screen = HrZonesScreen();
      await screen.controller.load();
      screen.controller.openEdgeSheet(3);

      // Zone 2 ends at the start minus one, so the start can go down to 114.
      for (var i = 0; i < 40; i++) {
        screen.controller.stepStartsAt(-1);
      }

      expect(screen.controller.draftStartBpm, 114);
      expect(screen.controller.canStepStartsAt(-1), isFalse);

      for (var i = 0; i < 40; i++) {
        screen.controller.stepStartsAt(1);
      }

      expect(screen.controller.draftStartBpm, 147);
      expect(screen.controller.canStepStartsAt(1), isFalse);
    });

    test('the last start stays below the max', () async {
      final screen = HrZonesScreen();
      await screen.controller.load();
      screen.controller.openEdgeSheet(5);

      for (var i = 0; i < 60; i++) {
        screen.controller.stepStartsAt(1);
      }

      expect(screen.controller.pageState, HrZonesPageState.editingEdge);
      expect(screen.controller.draftStartBpm, 185);
      expect(screen.controller.canStepStartsAt(1), isFalse);
    });

    test('Z2 upper edge 135 saves Z3 start 136 as 73 percent', () async {
      final screen = HrZonesScreen();
      await screen.controller.load();
      screen.controller.openEdgeSheet(2);

      // One percent of 186 a step: 130, 132, 133, 135.
      for (var i = 0; i < 3; i++) {
        screen.controller.stepEndsAt(1);
      }
      expect(screen.controller.draftEndBpm, 135);

      final ok = await screen.controller.saveEdgeDraft();

      expect(ok, isTrue);
      expect(screen.saves.single.maxHrBpm, isNull);
      expect(screen.saves.single.zoneStartsPct, [50, 60, 73, 80, 90]);
      expect(
        const HrZoneModel(
          maxHr: 186,
          startsPct: [50, 60, 73, 80, 90],
        ).startBpm(3),
        136,
      );
      expect(
        screen.controller.profile.value?.zoneStartsPct,
        [50, 60, 73, 80, 90],
      );
      expect(screen.controller.pageState, HrZonesPageState.saved);
    });

    test('what a step shows is what is saved and shown again', () async {
      final screen = HrZonesScreen(
        profile: const HrZoneProfile(
          maxHr: 190,
          source: MaxHrSource.age,
          fromServer: true,
        ),
      );
      await screen.controller.load();
      screen.controller.openEdgeSheet(2);
      final before = screen.controller.draftStartBpm!;

      screen.controller.stepStartsAt(1);
      final shown = screen.controller.draftStartBpm!;
      await screen.controller.saveEdgeDraft();

      expect(shown, greaterThan(before));
      expect(screen.controller.profile.value!.model.startBpm(2), shown);
    });

    test('a 4xx keeps the draft and shows the server message', () async {
      final screen = HrZonesScreen(
        saveError: const ApiException(
          type: ApiFailureType.clientError,
          path: '/api/hr-zones',
          statusCode: 422,
          code: 'invalid_zone_starts',
          message: 'Zone starts must be at least 2 bpm apart',
        ),
      );
      await screen.controller.load();
      screen.controller.openEdgeSheet(3);
      screen.controller.stepStartsAt(1);

      final ok = await screen.controller.saveEdgeDraft();

      expect(ok, isFalse);
      expect(screen.controller.pageState, HrZonesPageState.saveFailed);
      expect(screen.controller.editingZone.value, 3);
      expect(screen.controller.draftStartBpm, 133);
      expect(
        screen.controller.saveErrorMessage,
        'Zone starts must be at least 2 bpm apart',
      );
    });

    test('saving the usual zones sends the defaults as null', () async {
      final screen = HrZonesScreen();
      await screen.controller.load();
      screen.controller.openEdgeSheet(3);

      await screen.controller.saveEdgeDraft();

      expect(screen.saves.single.maxHrBpm, isNull);
      expect(screen.saves.single.zoneStartsPct, [
        50,
        60,
        70,
        80,
        90,
      ]);
    });

    test('saving while a manual max is set keeps the max', () async {
      final screen = HrZonesScreen(
        profile: const HrZoneProfile(
          maxHr: 185,
          source: MaxHrSource.manual,
          fromServer: true,
        ),
      );
      await screen.controller.load();
      screen.controller.openEdgeSheet(2);
      screen.controller.stepEndsAt(1);

      await screen.controller.saveEdgeDraft();

      expect(screen.saves.single.maxHrBpm, 185);
    });

    test('Back to usual zones resets the draft edges', () async {
      final screen = HrZonesScreen(profile: openPencilCustomHrZones);
      await screen.controller.load();
      screen.controller.openEdgeSheet(3);
      expect(screen.controller.draftStartBpm, 140);

      screen.controller.resetDraftToUsual();

      expect(screen.controller.draftStartBpm, 131);
      expect(screen.controller.draftEndBpm, 148);
    });
  });

  group('max sheet', () {
    test('setting max 185 saves manual and shows saved', () async {
      final screen = HrZonesScreen();
      await screen.controller.load();

      screen.controller.openMaxSheet();
      expect(screen.controller.pageState, HrZonesPageState.setMax);
      expect(screen.controller.draftMaxBpm, 186);

      screen.controller.stepMax(-1);
      final ok = await screen.controller.saveMaxDraft();

      expect(ok, isTrue);
      expect(screen.saves.single.maxHrBpm, 185);
      expect(screen.saves.single.zoneStartsPct, isNull);
      expect(screen.controller.profile.value?.maxHr, 185);
      expect(
        screen.controller.profile.value?.source,
        MaxHrSource.manual,
      );
      expect(screen.controller.pageState, HrZonesPageState.saved);
    });

    test('max stays inside 120 to 230', () async {
      final screen = HrZonesScreen();
      await screen.controller.load();
      screen.controller.openMaxSheet();

      for (var i = 0; i < 80; i++) {
        screen.controller.stepMax(-1);
      }
      expect(screen.controller.draftMaxBpm, 120);
      expect(screen.controller.canStepMaxDown, isFalse);

      for (var i = 0; i < 200; i++) {
        screen.controller.stepMax(1);
      }
      expect(screen.controller.draftMaxBpm, 230);
      expect(screen.controller.canStepMaxUp, isFalse);
    });

    test('a 4xx keeps the max draft and shows the message', () async {
      final screen = HrZonesScreen(
        saveError: const ApiException(
          type: ApiFailureType.clientError,
          path: '/api/hr-zones',
          statusCode: 422,
          code: 'invalid_max',
          message: 'Max heart rate must be 120 to 230',
        ),
      );
      await screen.controller.load();
      screen.controller.openMaxSheet();
      screen.controller.stepMax(-1);

      final ok = await screen.controller.saveMaxDraft();

      expect(ok, isFalse);
      expect(screen.controller.pageState, HrZonesPageState.saveFailed);
      expect(screen.controller.maxSheetOpen.value, isTrue);
      expect(screen.controller.draftMaxBpm, 185);
      expect(
        screen.controller.saveErrorMessage,
        'Max heart rate must be 120 to 230',
      );
    });

    test('saving the max keeps custom zone starts', () async {
      final screen = HrZonesScreen(profile: openPencilCustomHrZones);
      await screen.controller.load();
      screen.controller.openMaxSheet();
      screen.controller.stepMax(-1);

      await screen.controller.saveMaxDraft();

      expect(screen.saves.single.maxHrBpm, 185);
      expect(screen.saves.single.zoneStartsPct, [50, 60, 75, 80, 90]);
    });
  });

  group('reset confirm', () {
    test('Reset sends the usual zones and closes the dialog', () async {
      final screen = HrZonesScreen(profile: openPencilCustomHrZones);
      await screen.controller.load();

      screen.controller.openResetConfirm();
      expect(screen.controller.pageState, HrZonesPageState.resetConfirm);

      final ok = await screen.controller.confirmReset();

      expect(ok, isTrue);
      expect(screen.saves.single.maxHrBpm, isNull);
      expect(screen.saves.single.zoneStartsPct, isNull);
      expect(screen.controller.customZones, isFalse);
      expect(screen.controller.resetConfirmOpen.value, isFalse);
      expect(screen.controller.pageState, HrZonesPageState.saved);
    });

    test('Keep mine keeps the custom edges', () async {
      final screen = HrZonesScreen(profile: openPencilCustomHrZones);
      await screen.controller.load();
      screen.controller.openResetConfirm();

      screen.controller.cancelResetConfirm();

      expect(screen.controller.pageState, HrZonesPageState.fiveZones);
      expect(screen.controller.customZones, isTrue);
      expect(screen.saves, isEmpty);
    });
  });

  test('Learn it again clears the manual max and keeps custom edges', () async {
    final screen = HrZonesScreen(
      profile: const HrZoneProfile(
        maxHr: 185,
        source: MaxHrSource.manual,
        zoneStartsPct: [50, 60, 75, 80, 90],
        fromServer: true,
      ),
    );
    await screen.controller.load();

    final ok = await screen.controller.learnAgain();

    expect(ok, isTrue);
    expect(screen.saves.single.maxHrBpm, isNull);
    expect(screen.saves.single.zoneStartsPct, [50, 60, 75, 80, 90]);
    expect(screen.controller.profile.value?.source, MaxHrSource.age);
    expect(screen.controller.profile.value?.maxHr, 187);
  });

  test('Learn it again shows the max, source and zones the server returned', () async {
    final screen = HrZonesScreen(
      profile: const HrZoneProfile(
        maxHr: 185,
        source: MaxHrSource.manual,
        fromServer: true,
      ),
    );
    await screen.controller.load();
    const served = HrZoneProfile(
      maxHr: 201,
      source: MaxHrSource.learned,
      zoneStartsPct: [55, 65, 75, 85, 95],
      revision: 33,
      fromServer: true,
    );
    when(
      () => screen.service.save(
        maxHrBpm: any(named: 'maxHrBpm'),
        zoneStartsPct: any(named: 'zoneStartsPct'),
      ),
    ).thenAnswer((_) async => served);

    final ok = await screen.controller.learnAgain();

    expect(ok, isTrue);
    final shown = screen.controller.profile.value;
    expect(shown?.maxHr, 201);
    expect(shown?.source, MaxHrSource.learned);
    expect(shown?.zoneStartsPct, [55, 65, 75, 85, 95]);
    expect(shown?.revision, 33);
    expect(screen.controller.pageState, HrZonesPageState.saved);
  });
}
