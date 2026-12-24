import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/workouts/sport_history_storage.dart';
import 'package:heliolytics/modules/workouts/controllers/sport_chooser_controller.dart';

class _MockActivities extends Mock implements ActivitiesService {}

class _MockHistory extends Mock implements SportHistoryStorage {}

class _MockAuth extends Mock implements AuthKeyStorage {}

class _MockBand extends Mock implements BandSessionService {}

DateTime _now() => DateTime.utc(2026, 12, 11, 6);

ActivityMetric _workout({
  required String sportId,
  required DateTime startedAt,
  int durationSec = 2700,
  double? distanceM,
  int? sets,
  String sportName = '',
}) {
  final sport = sportById(sportId)!;
  return ActivityMetric(
    kind: ActivityKind.workout,
    dayKey: startedAt.toIso8601String().substring(0, 10),
    startedAt: startedAt,
    endedAt: startedAt.add(Duration(seconds: durationSec)),
    durationSec: durationSec,
    sportType: sport.strapType ?? 0,
    sportName: sportName,
    hasDetail: true,
    distanceM: distanceM,
    sets: sets,
    sportId: sportId,
  );
}

/// Run 4 workouts, Strength 3 and Yoga 2 in the last 30 days, plus a named
/// HIIT session. The newest workouts are Run (Mon 7 Dec), the named HIIT
/// session (Tue 1 Dec) and Yoga (Sun 29 Nov).
List<ActivityMetric> _usualRows() => [
  _workout(
    sportId: 'run',
    startedAt: DateTime.utc(2026, 12, 7, 5),
    durationSec: 2538,
    distanceM: 6900,
  ),
  _workout(
    sportId: 'run',
    startedAt: DateTime.utc(2026, 11, 24, 5),
    durationSec: 2400,
    distanceM: 6500,
  ),
  _workout(
    sportId: 'run',
    startedAt: DateTime.utc(2026, 11, 20, 5),
    durationSec: 2300,
    distanceM: 6200,
  ),
  _workout(
    sportId: 'run',
    startedAt: DateTime.utc(2026, 11, 16, 5),
    durationSec: 2200,
    distanceM: 6000,
  ),
  _workout(
    sportId: 'strength',
    startedAt: DateTime.utc(2026, 11, 26, 5),
    durationSec: 3000,
    sets: 4,
  ),
  _workout(
    sportId: 'strength',
    startedAt: DateTime.utc(2026, 11, 19, 5),
    durationSec: 2700,
    sets: 5,
  ),
  _workout(
    sportId: 'strength',
    startedAt: DateTime.utc(2026, 11, 12, 5),
    durationSec: 2500,
    sets: 3,
  ),
  _workout(
    sportId: 'yoga',
    startedAt: DateTime.utc(2026, 11, 29, 5),
    durationSec: 2700,
  ),
  _workout(
    sportId: 'yoga',
    startedAt: DateTime.utc(2026, 11, 15, 5),
    durationSec: 2400,
  ),
  _workout(
    sportId: 'hiit',
    startedAt: DateTime.utc(2026, 12, 1, 5),
    durationSec: 2400,
    sportName: 'Tue intervals',
  ),
];

/// OpenPencil 05's recent chips: Trail run, the named HIIT session and Yoga.
List<ActivityMetric> _changeRows() => [
  _workout(
    sportId: 'trail_run',
    startedAt: DateTime.utc(2026, 12, 10, 5),
    durationSec: 3000,
    distanceM: 7200,
  ),
  _workout(
    sportId: 'hiit',
    startedAt: DateTime.utc(2026, 12, 1, 5),
    durationSec: 2400,
    sportName: 'Tue intervals',
  ),
  _workout(
    sportId: 'yoga',
    startedAt: DateTime.utc(2026, 11, 29, 5),
    durationSec: 2700,
  ),
];

/// Builds the sport chooser data for the OpenPencil states.
class SportChooserFixture {
  SportChooserFixture._({
    required this.rows,
    this.strapReady = true,
    this.query = '',
    this.mode = SportChooserMode.start,
    this.currentSportId,
    this.currentDetail,
    this.expanded,
    this.pending = false,
    this.fetchFails = false,
    this.saved,
  });

  /// OpenPencil 00: Run, Strength and Yoga as usuals, Run, Tue intervals and Yoga as
  /// recents.
  factory SportChooserFixture.usual({bool strapReady = true}) =>
      SportChooserFixture._(rows: _usualRows(), strapReady: strapReady);

  /// Three recent workouts of [sportId], so it is the usual sport.
  factory SportChooserFixture.usualOf(String sportId) => SportChooserFixture._(
    rows: [
      for (final day in [7, 5, 3])
        _workout(sportId: sportId, startedAt: DateTime.utc(2026, 12, day, 5)),
    ],
  );

  /// OpenPencil 01: the usual data with `cl` typed into the search field.
  factory SportChooserFixture.search() =>
      SportChooserFixture._(rows: _usualRows(), query: 'cl');

  /// OpenPencil 02: the usual data with a query that matches no sport.
  factory SportChooserFixture.noResults({String query = 'kayak'}) =>
      SportChooserFixture._(rows: _usualRows(), query: query);

  /// OpenPencil 03: a user with no workouts.
  factory SportChooserFixture.newUser({bool strapReady = true}) =>
      SportChooserFixture._(rows: const [], strapReady: strapReady);

  /// OpenPencil 04 and 09 to 13: the usual data with one family open.
  factory SportChooserFixture.expanded(SportFamily family) =>
      SportChooserFixture._(rows: _usualRows(), expanded: family);

  /// OpenPencil 05: replacing Run with the newest recent sport.
  factory SportChooserFixture.change() => SportChooserFixture._(
    rows: _changeRows(),
    mode: SportChooserMode.change,
    currentSportId: 'run',
    currentDetail: '5 km goal \u00b7 outdoor',
  );

  /// OpenPencil 06: the fetch has not answered yet.
  factory SportChooserFixture.loading() =>
      SportChooserFixture._(rows: _usualRows(), pending: true);

  /// OpenPencil 07: the fetch failed and nothing is saved.
  factory SportChooserFixture.failed() =>
      SportChooserFixture._(rows: const [], fetchFails: true);

  /// OpenPencil 08: the fetch failed and the saved copy is shown.
  factory SportChooserFixture.offline() => SportChooserFixture._(
    rows: const [],
    fetchFails: true,
    saved: _usualRows(),
  );

  final List<ActivityMetric> rows;
  final bool strapReady;
  final String query;
  final SportChooserMode mode;
  final String? currentSportId;
  final String? currentDetail;
  final SportFamily? expanded;
  final bool pending;
  final bool fetchFails;
  final List<ActivityMetric>? saved;

  SportChooserController put() {
    final activities = _MockActivities();
    final history = _MockHistory();
    final auth = _MockAuth();
    final band = _MockBand();
    when(() => band.snapshot).thenReturn(
      const BandSessionSnapshot(linkState: BandLinkState.connected).obs,
    );
    when(() => auth.read()).thenAnswer((_) async => strapReady ? 'key' : null);
    when(() => history.read()).thenAnswer((_) async => saved);
    when(() => history.save(rows)).thenAnswer((_) async {});
    when(() => activities.fetchRange(any(), any())).thenAnswer((_) {
      if (pending) return Completer<List<ActivityMetric>>().future;
      if (fetchFails) {
        return Future<List<ActivityMetric>>.error(Exception('offline'));
      }
      return Future.value(rows);
    });
    final controller = SportChooserController(
      activities: activities,
      history: history,
      auth: auth,
      band: band,
      mode: mode,
      currentSportId: currentSportId,
      currentDetail: currentDetail,
      now: _now,
    );
    Get.put(controller);
    if (query.isNotEmpty) controller.setQuery(query);
    if (expanded != null) controller.toggleFamily(expanded!);
    return controller;
  }
}
