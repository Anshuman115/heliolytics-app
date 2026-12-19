import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/modules/all_workouts/controllers/all_workouts_controller.dart';
import 'package:heliolytics/app/modules/all_workouts/views/all_workouts_copy.dart';

import '../support/all_workouts_fixture.dart';

void main() {
  setUpAll(() => registerFallbackValue(''));

  late MockAllWorkoutsActivities activities;
  late ConnectivityState connectivity;

  setUp(() {
    activities = MockAllWorkoutsActivities();
    connectivity = ConnectivityState();
  });

  AllWorkoutsController controller() => AllWorkoutsController(
    activities: activities,
    connectivity: connectivity,
    now: allWorkoutsNow,
  );

  void stubRows(List<ActivityMetric> rows) {
    when(
      () => activities.fetchRange(
        any(),
        any(),
        sport: any(named: 'sport'),
        sportType: any(named: 'sportType'),
      ),
    ).thenAnswer((_) async => rows);
  }

  test('loading while the first read runs', () async {
    final gate = Completer<List<ActivityMetric>>();
    when(
      () => activities.fetchRange(
        any(),
        any(),
        sport: any(named: 'sport'),
        sportType: any(named: 'sportType'),
      ),
    ).thenAnswer((_) => gate.future);
    final subject = controller();

    final pending = subject.load();
    expect(subject.state, AllWorkoutsState.loading);

    gate.complete([allWorkoutsRow()]);
    await pending;
    expect(subject.state, AllWorkoutsState.list);
  });

  test('reads the 30 days ending today and lists newest first', () async {
    final late = allWorkoutsRow(
      id: 'act_late',
      dayKey: '2026-11-30',
      startedAt: DateTime.utc(2026, 11, 30, 1, 40),
    );
    final early = allWorkoutsRow(
      id: 'act_early',
      dayKey: '2026-11-30',
      startedAt: DateTime.utc(2026, 11, 30, 0, 30),
    );
    final day29 = allWorkoutsRow(
      id: 'act_29',
      dayKey: '2026-11-29',
      startedAt: DateTime.utc(2026, 11, 29, 5),
      sportType: 52,
      sportName: 'Strength',
    );
    final day28 = allWorkoutsRow(
      id: 'act_28',
      dayKey: '2026-11-28',
      startedAt: DateTime.utc(2026, 11, 27, 22),
      sportType: 60,
      sportName: 'Yoga',
    );
    final old = allWorkoutsRow(
      id: 'act_old',
      dayKey: '2026-10-31',
      startedAt: DateTime.utc(2026, 10, 30, 22),
    );
    stubRows([day28, day29, early, old, late]);

    final subject = controller();
    await subject.load();

    verify(
      () => activities.fetchRange(
        '2026-11-01',
        '2026-11-30',
        sport: any(named: 'sport'),
        sportType: any(named: 'sportType'),
      ),
    ).called(1);
    expect(subject.state, AllWorkoutsState.list);
    expect(subject.status.value, LoadStatus.ready);
    expect(subject.rows.map((row) => row.id), [
      'act_late',
      'act_early',
      'act_29',
      'act_28',
    ]);
    expect(subject.dayGroups.map((group) => group.dayKey), [
      '2026-11-30',
      '2026-11-29',
      '2026-11-28',
    ]);
    expect(subject.count30, 4);
    expect(AllWorkoutsCopy.heroCaption(subject.filter.value), 'RECORDED \u00b7 30 DAYS');
    expect(AllWorkoutsCopy.heroUnit(subject.filter.value), 'workouts');
  });

  test('recent dots mark the visible days and today', () async {
    stubRows([
      allWorkoutsRow(
        dayKey: '2026-11-30',
        startedAt: DateTime.utc(2026, 11, 30, 1, 40),
      ),
      allWorkoutsRow(
        id: 'act_28',
        dayKey: '2026-11-28',
        startedAt: DateTime.utc(2026, 11, 27, 22),
      ),
    ]);

    final subject = controller();
    await subject.load();

    final dots = subject.recentDots;
    expect(dots, hasLength(10));
    expect(dots[9], DotKind.today);
    expect(dots[8], DotKind.empty);
    expect(dots[7], DotKind.good);
    expect(dots.take(7), everyElement(DotKind.empty));
  });

  test('the filter sends sport and narrows to that sport', () async {
    final run = allWorkoutsRow(
      id: 'act_run',
      sportType: 1,
      sportName: 'Outdoor Running',
    );
    final walk = allWorkoutsRow(
      id: 'act_walk',
      sportType: 3,
      sportName: 'Walking',
      auto: true,
    );
    final strength = allWorkoutsRow(
      id: 'act_strength',
      sportType: 52,
      sportName: 'Strength',
    );
    stubRows([run, walk, strength]);

    final subject = controller();
    await subject.load();
    expect(subject.rows, hasLength(3));
    expect(subject.state, AllWorkoutsState.list);

    when(
      () => activities.fetchRange(
        any(),
        any(),
        sport: any(named: 'sport'),
        sportType: any(named: 'sportType'),
      ),
    ).thenAnswer((invocation) async {
      final sport = invocation.namedArguments[#sport] as String?;
      if (sport == 'run') return [run, walk];
      return [run, walk, strength];
    });

    await subject.selectFilter(AllWorkoutsFilter.run);

    verify(
      () => activities.fetchRange(
        '2026-11-01',
        '2026-11-30',
        sport: 'run',
        sportType: 1,
      ),
    ).called(1);
    expect(subject.filter.value, AllWorkoutsFilter.run);
    expect(subject.state, AllWorkoutsState.filtered);
    expect(subject.rows.map((row) => row.id), ['act_run']);
    expect(subject.count30, 1);
    expect(AllWorkoutsCopy.heroCaption(subject.filter.value), 'RUNS \u00b7 30 DAYS');
    expect(AllWorkoutsCopy.heroUnit(subject.filter.value), 'runs');

    await subject.selectFilter(AllWorkoutsFilter.strength);
    verify(
      () => activities.fetchRange(
        '2026-11-01',
        '2026-11-30',
        sport: 'strength',
        sportType: 52,
      ),
    ).called(1);
    expect(subject.rows.map((row) => row.id), ['act_strength']);
  });

  test('empty when no visible row remains', () async {
    stubRows(const []);

    final subject = controller();
    await subject.load();

    expect(subject.state, AllWorkoutsState.empty);
    expect(subject.count30, 0);
    expect(subject.recentDots, everyElement(DotKind.empty));
    expect(subject.dayGroups, isEmpty);
  });

  test('error when the read fails', () async {
    when(
      () => activities.fetchRange(
        any(),
        any(),
        sport: any(named: 'sport'),
        sportType: any(named: 'sportType'),
      ),
    ).thenThrow(StateError('api down'));

    final subject = controller();
    await subject.load();

    expect(subject.status.value, LoadStatus.failed);
    expect(subject.state, AllWorkoutsState.error);
  });

  test('offline while the phone shows a saved copy', () async {
    stubRows([allWorkoutsRow()]);

    final subject = controller();
    await subject.load();
    expect(subject.state, AllWorkoutsState.list);

    connectivity.offline.value = true;
    expect(subject.state, AllWorkoutsState.offline);
  });

  test('an unknown sport without load fields shows the drawn fallbacks', () async {
    stubRows([
      allWorkoutsRow(
        dayKey: '2026-11-28',
        startedAt: DateTime.utc(2026, 11, 27, 22),
        sportType: 9999,
        sportName: '',
        trainingLoad: null,
        loadVsUsual: null,
        auto: null,
      ),
    ]);

    final subject = controller();
    await subject.load();

    final row = subject.rows.single;
    expect(row.title, 'Activity 9999');
    expect(AllWorkoutsCopy.loadText(row.trainingLoad), 'Load \u2014');
    expect(AllWorkoutsCopy.aboveUsual(row.loadVsUsual), isFalse);
  });
}
