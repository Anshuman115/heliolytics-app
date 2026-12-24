// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/modules/workouts/controllers/sport_chooser_controller.dart';
import 'package:heliolytics/modules/workouts/views/sport_chooser_copy.dart';
import 'package:heliolytics/modules/workouts/views/sport_recent_row.dart';
import 'package:heliolytics/modules/workouts/views/sport_search_results.dart';

/// The bottom button: start, choose or switch to a sport.
class SportChooserCta extends StatelessWidget {
  const SportChooserCta({super.key, required this.controller});

  final SportChooserController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.mode == SportChooserMode.change) {
        final target = sportChangeChoice(controller);
        if (target != null) {
          return TdButton(
            label: SportChooserCopy.switchTo(target.name),
            icon: TdIcons.arrowRightLeft,
            onPressed: () => Get.back<Sport>(result: target),
          );
        }
      }
      final family = controller.expanded.value;
      if (family != null) {
        final sports = controller.familySports(family);
        final selected = controller.selected.value;
        final target = selected != null && selected.family == family
            ? selected
            : (sports.isEmpty ? null : sports.first);
        if (target != null) {
          return TdButton(
            label: SportChooserCopy.start(target.name),
            icon: TdIcons.play,
            onPressed: () => openReady(target),
          );
        }
      }
      final querying = controller.query.value.trim().isNotEmpty;
      final chosen = querying ? sportSearchChoice(controller) : null;
      final sport = chosen ?? controller.selected.value;
      final (label, icon) = switch ((querying, controller.noResults, sport)) {
        (true, true, _) => (SportChooserCopy.startAsWorkout, TdIcons.play),
        (true, false, final Sport picked) => (
          SportChooserCopy.choose(picked.name),
          TdIcons.arrowRight,
        ),
        (false, _, final Sport picked) => (
          SportChooserCopy.start(picked.name),
          TdIcons.play,
        ),
        _ => (SportChooserCopy.justStart, TdIcons.play),
      };
      return TdButton(
        label: label,
        icon: icon,
        onPressed: () => openReady(sport ?? controller.startSport),
      );
    });
  }
}

/// Opens the Ready page of [sport].
void openReady(Sport sport) => unawaited(
  Get.toNamed<void>(
    Routes.workoutReady,
    parameters: {Routes.sportParam: sport.id},
  ),
);
