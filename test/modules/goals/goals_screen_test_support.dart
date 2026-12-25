import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/goals.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/modules/goals/controllers/goals_controller.dart';
import 'package:heliolytics/modules/goals/views/goals_view.dart';
import 'package:heliolytics/modules/you/views/you_view.dart';

import '../you/you_test_support.dart' show YouFixture;

import 'goals_test_support.dart';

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
