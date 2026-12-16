import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/goals.dart';
import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/modules/goals/controllers/goals_and_bests_controller.dart';
import 'package:heliolytics/app/modules/goals/controllers/goals_controller.dart';
import 'package:heliolytics/app/modules/goals/views/goals_and_bests_view.dart';
import 'package:heliolytics/app/modules/goals/views/goals_view.dart';
import 'package:heliolytics/app/modules/you/views/you_view.dart';

import '../you/you_test_support.dart' show YouFixture;

import 'goals_test_support.dart';

/// Loads the app's three font families, so text measures as it does on the
/// phone instead of falling back to the test font.
Future<void> loadGoalsAppFonts() async {
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    if (!const {'Space Grotesk', 'Caveat', 'Space Mono'}.contains(family)) {
      continue;
    }
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

/// The Thursday the OpenPencil week marks as today, with Monday and Tuesday worked.
const String openPencilToday = '2026-12-03';

/// The OpenPencil week: three workouts of four, Monday and Tuesday ticked.
Rewards openPencilRewards() => rewards(
  count: 3,
  goal: 4,
  days: const ['2026-11-30', '2026-12-01'],
  current: 6,
  bestStreak: 9,
  bests: openPencilBests(),
);

/// The six bests the OpenPencil tiles draw.
List<PersonalBest> openPencilBests() => [
  bestEntry(BestKind.fastest1k, 298, unit: 's', dayKey: '2026-12-02'),
  bestEntry(BestKind.fastest5k, 1600, unit: 's', dayKey: '2026-11-12'),
  bestEntry(BestKind.longestRun, 8200, unit: 'm', dayKey: '2026-11-21'),
  bestEntry(
    BestKind.heaviestLift,
    80,
    unit: 'kg',
    dayKey: '2026-11-28',
    label: 'Squat',
  ),
  bestEntry(BestKind.mostSteps, 18420, dayKey: '2026-11-14'),
];

/// One Goals sheet over the You page, for captures and view tests.
class GoalsScreen {
  /// A sheet whose read never answers, with the state written straight in, so
  /// a capture can set the draft without the read clearing it.
  factory GoalsScreen.captured({Goals? value}) =>
      GoalsScreen(value: value, pending: true, captured: true);

  GoalsScreen({
    Goals? value,
    bool pending = false,
    bool fails = false,
    bool captured = false,
    bool savedCopy = false,
  }) {
    if (savedCopy) connectivity.markSavedCopy(DateTime.utc(2026, 12, 3, 5));
    if (pending) {
      when(() => service.fetch()).thenAnswer((_) => Completer<Goals>().future);
    } else if (fails) {
      when(() => service.fetch()).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/goals',
        ),
      );
    } else {
      when(() => service.fetch()).thenAnswer((_) async => value ?? goals());
    }
    controller = GoalsController(goals: service, connectivity: connectivity);
    Get.put<GoalsController>(controller);
    if (captured) {
      controller.goals.value = value ?? goals();
      controller.status.value = LoadStatus.ready;
    } else if (pending) {
      controller.status.value = LoadStatus.loading;
    }
  }

  final MockGoalsService service = MockGoalsService();
  final ConnectivityState connectivity = ConnectivityState();
  late final GoalsController controller;

  Widget view() => const GoalsView();
}

/// The goals route's frame: the You page behind the route's scrim, as the non
/// opaque route draws it over the shell.
Widget goalsOverYou(Widget route) {
  YouFixture.loaded(syncedAgo: const Duration(minutes: 12)).put();
  return Stack(fit: StackFit.expand, children: [const YouView(), route]);
}

/// One Goals and bests page over the three services, for captures and view
/// tests.
class BestsScreen {
  BestsScreen({
    Rewards? value,
    Goals? goalsValue,
    String? note = 'six weeks steady',
    bool pending = false,
    bool fails = false,
    DateTime? savedCopyAt,
    BestKind? bestKind,
    PersonalBest? bestValue,
  }) {
    if (pending) {
      when(
        () => rewardsService.fetch(),
      ).thenAnswer((_) => Completer<Rewards>().future);
    } else if (fails) {
      when(() => rewardsService.fetch()).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/rewards',
        ),
      );
    } else {
      when(
        () => rewardsService.fetch(),
      ).thenAnswer((_) async => value ?? openPencilRewards());
    }
    when(
      () => goalsService.fetch(),
    ).thenAnswer((_) async => goalsValue ?? goals());
    when(() => notesService.fetchDay(openPencilToday)).thenAnswer(
      (_) async => DayNotes(
        dayKey: openPencilToday,
        notes: note == null
            ? const <String, String>{}
            : {GoalsAndBestsController.noteSlot: note},
      ),
    );
    if (savedCopyAt != null) connectivity.markSavedCopy(savedCopyAt);
    if (bestKind != null) {
      when(
        () => rewardsService.fetchBest(bestKind),
      ).thenAnswer((_) async => bestValue ?? PersonalBest(kind: bestKind));
    }
    controller = GoalsAndBestsController(
      rewards: rewardsService,
      goals: goalsService,
      notes: notesService,
      connectivity: connectivity,
      today: () => openPencilToday,
    );
    Get.put<GoalsAndBestsController>(controller);
  }

  final MockRewardsService rewardsService = MockRewardsService();
  final MockGoalsService goalsService = MockGoalsService();
  final MockNotesService notesService = MockNotesService();
  final ConnectivityState connectivity = ConnectivityState();
  late final GoalsAndBestsController controller;

  Widget view() => const GoalsAndBestsView();
}

/// A page scrolled to a fixed offset once it has laid out, for OpenPencil frames that
/// capture the same page scrolled.
class ScrolledTo extends StatefulWidget {
  const ScrolledTo({super.key, required this.offset, required this.child});

  final double offset;
  final Widget child;

  @override
  State<ScrolledTo> createState() => _ScrolledToState();
}

class _ScrolledToState extends State<ScrolledTo> {
  final ScrollController _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_controller.hasClients) {
        _controller.jumpTo(widget.offset);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      PrimaryScrollController(controller: _controller, child: widget.child);
}
