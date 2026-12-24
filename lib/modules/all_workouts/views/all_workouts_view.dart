// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_banner.dart';
import 'package:heliolytics/core/widgets/components/td_back_bar.dart';
import 'package:heliolytics/core/widgets/components/td_icon_button.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/data/models/edit_workout_request.dart';
import 'package:heliolytics/modules/all_workouts/controllers/all_workouts_controller.dart';
import 'package:heliolytics/modules/all_workouts/views/all_workouts_bests.dart';
import 'package:heliolytics/modules/all_workouts/views/all_workouts_copy.dart';
import 'package:heliolytics/modules/all_workouts/views/all_workouts_hero.dart';
import 'package:heliolytics/modules/all_workouts/views/all_workouts_list.dart';
import 'package:heliolytics/modules/all_workouts/views/all_workouts_states.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Workouts › All workouts: the last 30 days of workouts, newest first.
class AllWorkoutsView extends GetView<AllWorkoutsController> {
  const AllWorkoutsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      return TdScreen(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            TdBackBar(
              title: AllWorkoutsCopy.title,
              actions: [
                TdIconButton(
                  icon: TdIcons.plus,
                  iconSize: 17,
                  label: AllWorkoutsCopy.addWorkout,
                  onPressed: _addWorkout,
                ),
              ],
            ),
            _body(state),
          ],
        ),
      );
    });
  }

  Widget _body(AllWorkoutsState state) {
    if (state == AllWorkoutsState.loading) return const AllWorkoutsLoading();
    if (state == AllWorkoutsState.error) {
      return AllWorkoutsError(onRetry: controller.load);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        if (state == AllWorkoutsState.offline)
          TdBanner(
            icon: TdIcons.wifiOff,
            title: AllWorkoutsCopy.offlineTitle,
            subtitle: AllWorkoutsCopy.savedCopy,
            actionLabel: AllWorkoutsCopy.retry,
            onAction: () => unawaited(controller.load()),
            radius: TdSize.rCard,
          ),
        AllWorkoutsHero(controller: controller),
        AllWorkoutsBests(controller: controller),
        AllWorkoutsFilters(controller: controller),
        if (state == AllWorkoutsState.empty)
          AllWorkoutsEmpty(
            title: AllWorkoutsCopy.emptyTitle(controller.filter.value),
            onStart: _startWorkout,
            onAdd: _addWorkout,
          )
        else
          AllWorkoutsList(controller: controller),
      ],
    );
  }

  void _startWorkout() => Get.toNamed<void>(Routes.workoutSportChooser);

  void _addWorkout() {
    Get.toNamed<void>(
      Routes.editWorkout,
      arguments: EditWorkoutRequest.add(
        dayKey: controller.todayKey,
        sportId: controller.addSportId,
      ),
    );
  }
}
