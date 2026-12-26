import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/workouts/sport_history_storage.dart';
import 'package:heliolytics/modules/workouts/controllers/sport_chooser_controller.dart';

import '../../../support/haptics_support.dart';

class _MockActivities extends Mock implements ActivitiesService {}

class _MockHistory extends Mock implements SportHistoryStorage {}

class _MockAuth extends Mock implements AuthKeyStorage {}

class _MockBand extends Mock implements BandSessionService {}

const _connected = BandSessionSnapshot(linkState: BandLinkState.connected);

/// 11 December 2026, 06:00 UTC.
DateTime _now() => DateTime.utc(2026, 12, 11, 6, 0);

class _Harness {
  _Harness({
    List<ActivityMetric> fetched = const [],
    List<ActivityMetric>? copy,
    bool fails = false,
    String? key = 'auth-key',
  }) {
    when(() => auth.read()).thenAnswer((_) async => key);
    when(() => band.snapshot).thenReturn(snapshot);
    when(() => history.read()).thenAnswer((_) async => copy);
    when(() => history.save(any())).thenAnswer((invocation) async {
      lastSaved = invocation.positionalArguments.first as List<ActivityMetric>;
    });
    if (fails) {
      when(() => activities.fetchRange(any(), any())).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/activities',
        ),
      );
    } else {
      when(
        () => activities.fetchRange(any(), any()),
      ).thenAnswer((_) async => fetched);
    }
  }

  final activities = _MockActivities();
  final history = _MockHistory();
  final auth = _MockAuth();
  final band = _MockBand();
  final snapshot = const BandSessionSnapshot().obs;
  List<ActivityMetric>? lastSaved;

  SportChooserController controller({
    SportChooserMode mode = SportChooserMode.start,
    String? currentSportId,
  }) => SportChooserController(
    activities: activities,
    history: history,
    auth: auth,
    band: band,
    mode: mode,
    currentSportId: currentSportId,
    now: _now,
  );
}

ActivityMetric _workout({
  required DateTime startedAt,
  String? sportId,
  int sportType = 1,
  String sportName = '',
  ActivityKind kind = ActivityKind.workout,
}) => ActivityMetric(
  kind: kind,
  dayKey: '2026-12-01',
  startedAt: startedAt,
  endedAt: startedAt.add(const Duration(minutes: 40)),
  durationSec: 2400,
  sportType: sportType,
  sportName: sportName,
  hasDetail: kind == ActivityKind.workout,
  sportId: sportId,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => registerFallbackValue(<ActivityMetric>[]));

  group('SportChooserController strap status', () {
    test('a saved key with the strap connected', () async {
      final harness = _Harness()..snapshot.value = _connected;
      final controller = harness.controller()..onInit();
      await pumpEventQueue();

      expect(controller.strapReady.value, isTrue);
      expect(controller.strapConnected.value, isTrue);
    });

    test('a saved key with the strap not connected', () async {
      final harness = _Harness();
      final controller = harness.controller()..onInit();
      await pumpEventQueue();

      expect(controller.strapReady.value, isTrue);
      expect(controller.strapConnected.value, isFalse);
    });

    test('follows the link while open and stops once closed', () async {
      final harness = _Harness();
      final controller = harness.controller()..onInit();

      harness.snapshot.value = _connected;
      expect(controller.strapConnected.value, isTrue);
      harness.snapshot.value = const BandSessionSnapshot();
      expect(controller.strapConnected.value, isFalse);

      controller.onClose();
      harness.snapshot.value = _connected;
      expect(controller.strapConnected.value, isFalse);
    });

    test('no saved key shows no strap status', () async {
      final harness = _Harness(key: null)..snapshot.value = _connected;
      final controller = harness.controller()..onInit();
      await pumpEventQueue();

      expect(controller.strapReady.value, isFalse);
    });
  });

  group('SportChooserController lists', () {
    test(
      'usual keeps the top 3 by count, ties to the latest workout',
      () async {
        final harness = _Harness(
          fetched: [
            _workout(startedAt: DateTime.utc(2026, 12, 1, 5), sportId: 'run'),
            _workout(startedAt: DateTime.utc(2026, 12, 3, 5), sportId: 'run'),
            _workout(startedAt: DateTime.utc(2026, 12, 10, 5), sportId: 'run'),
            _workout(startedAt: DateTime.utc(2026, 12, 2, 5), sportId: 'yoga'),
            _workout(startedAt: DateTime.utc(2026, 12, 9, 5), sportId: 'yoga'),
            _workout(startedAt: DateTime.utc(2026, 12, 4, 5), sportType: 52),
            _workout(startedAt: DateTime.utc(2026, 12, 6, 5), sportType: 52),
            _workout(startedAt: DateTime.utc(2026, 12, 8, 5), sportId: 'walk'),
          ],
        );

        final controller = harness.controller();
        await controller.load();

        expect(controller.status.value, LoadStatus.ready);
        expect(controller.strapReady.value, isTrue);
        expect(controller.offline.value, isFalse);
        expect(controller.usual.map((u) => u.sport.id), [
          'run',
          'yoga',
          'strength',
        ]);
        expect(controller.usual.map((u) => u.count), [3, 2, 2]);
        expect(
          controller.usual.first.last.startedAt,
          DateTime.utc(2026, 12, 10, 5),
        );
        expect(controller.selected.value?.id, 'run');
        expect(controller.isNewUser, isFalse);
      },
    );

    test(
      'recent is distinct sports newest first, titled by sportName',
      () async {
        final harness = _Harness(
          fetched: [
            _workout(startedAt: DateTime.utc(2026, 12, 10, 5), sportId: 'yoga'),
            _workout(
              startedAt: DateTime.utc(2026, 12, 11, 5),
              sportId: 'run',
              sportName: 'Tue intervals',
            ),
            _workout(
              startedAt: DateTime.utc(2026, 12, 5, 5),
              sportId: 'run',
              sportName: 'Run',
            ),
            _workout(
              startedAt: DateTime.utc(2026, 12, 9, 5),
              sportId: 'walk',
              sportName: 'Walk',
            ),
          ],
        );

        final controller = harness.controller();
        await controller.load();

        expect(controller.recent.map((r) => r.sport.id), [
          'run',
          'yoga',
          'walk',
        ]);
        expect(controller.recent.map((r) => r.title), [
          'Tue intervals',
          'Yoga',
          'Walk',
        ]);
      },
    );

    test('auto rows are ignored', () async {
      final harness = _Harness(
        fetched: [
          _workout(
            startedAt: DateTime.utc(2026, 12, 10, 5),
            sportId: 'run',
            kind: ActivityKind.auto,
          ),
          _workout(startedAt: DateTime.utc(2026, 12, 9, 5), sportId: 'yoga'),
        ],
      );

      final controller = harness.controller();
      await controller.load();

      expect(controller.usual.map((u) => u.sport.id), ['yoga']);
      expect(controller.recent.map((r) => r.sport.id), ['yoga']);
    });

    test('a strap only workout maps through its strap type', () async {
      final harness = _Harness(
        fetched: [
          _workout(startedAt: DateTime.utc(2026, 12, 10, 5), sportType: 1),
        ],
      );

      final controller = harness.controller();
      await controller.load();

      expect(controller.usual.single.sport.id, 'run');
      expect(controller.recent.single.sport.id, 'run');
      expect(controller.recent.single.title, 'Run');
    });
  });

  group('SportChooserController states', () {
    test('a user with no workouts is new and starts free training', () async {
      final harness = _Harness();

      final controller = harness.controller();
      await controller.load();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.isNewUser, isTrue);
      expect(controller.usual, isEmpty);
      expect(controller.recent, isEmpty);
      expect(controller.selected.value, isNull);
      expect(controller.startSport.id, 'free_training');
      expect(controller.firstWorkoutSports.map((s) => s.id), [
        'run',
        'walk',
        'strength',
      ]);
    });

    test('a failed fetch shows the saved copy as offline', () async {
      final harness = _Harness(
        fails: true,
        copy: [
          _workout(startedAt: DateTime.utc(2026, 12, 9, 5), sportId: 'yoga'),
        ],
      );

      final controller = harness.controller();
      await controller.load();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.offline.value, isTrue);
      expect(controller.isNewUser, isFalse);
      expect(controller.usual.single.sport.id, 'yoga');
      expect(controller.recent.single.sport.id, 'yoga');
      expect(controller.selected.value?.id, 'yoga');
    });

    test('a failed fetch with no copy fails', () async {
      final harness = _Harness(fails: true);

      final controller = harness.controller();
      await controller.load();

      expect(controller.status.value, LoadStatus.failed);
      expect(controller.offline.value, isFalse);
      expect(controller.isNewUser, isFalse);
      expect(controller.usual, isEmpty);
      expect(controller.recent, isEmpty);
      expect(controller.selected.value, isNull);
    });

    test('a successful load saves the rows', () async {
      final rows = [
        _workout(startedAt: DateTime.utc(2026, 12, 10, 5), sportId: 'run'),
      ];
      final harness = _Harness(fetched: rows);

      await harness.controller().load();

      expect(harness.lastSaved, same(rows));
      verify(
        () => harness.activities.fetchRange('2026-11-12', '2026-12-11'),
      ).called(1);
    });
  });

  group('SportChooserController selection', () {
    test('search finds matches and reports none', () async {
      final controller = _Harness().controller();
      await controller.load();

      controller.setQuery('cl');
      expect(controller.results.map((s) => s.id), [
        'outdoor_cycling',
        'indoor_cycling',
        'climbing',
        'rock_climbing',
      ]);
      expect(controller.noResults, isFalse);

      controller.setQuery('zzz');
      expect(controller.results, isEmpty);
      expect(controller.noResults, isTrue);

      controller.clearQuery();
      expect(controller.results, isEmpty);
      expect(controller.noResults, isFalse);
    });

    test('a family opens and the same family closes', () async {
      final controller = _Harness().controller();
      await controller.load();

      expect(controller.expanded.value, isNull);

      controller.toggleFamily(SportFamily.distance);
      expect(controller.expanded.value, SportFamily.distance);
      expect(controller.familySports(SportFamily.distance), hasLength(10));
      expect(controller.familyCount(SportFamily.distance), 10);

      controller.toggleFamily(SportFamily.distance);
      expect(controller.expanded.value, isNull);

      controller.toggleFamily(SportFamily.games);
      expect(controller.expanded.value, SportFamily.games);
    });

    test('only another sport is felt, not the one loaded first', () async {
      final felt = recordHaptics();
      final controller = _Harness(
        fetched: [
          _workout(startedAt: DateTime.utc(2026, 12, 1, 5), sportId: 'run'),
        ],
      ).controller();
      await controller.load();
      expect(controller.selected.value?.id, 'run');

      controller.select(sportById('run')!);
      expect(felt, isEmpty);

      controller.select(sportById('walk')!);
      controller.select(sportById('walk')!);
      expect(felt, [selectionTick]);
    });

    test('change mode carries the sport being replaced', () async {
      final controller = _Harness().controller(
        mode: SportChooserMode.change,
        currentSportId: 'run',
      );
      await controller.load();

      expect(controller.currentSport?.id, 'run');
      expect(controller.selected.value, isNull);

      controller.select(sportById('trail_run')!);
      expect(controller.currentSport?.id, 'run');

      final startMode = _Harness().controller(currentSportId: 'run');
      await startMode.load();
      expect(startMode.currentSport, isNull);
    });
  });
}
