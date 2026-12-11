// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_copy.dart';

/// The goal tabs under the header: one segment per mode the sport offers.
class ReadyGoalTabs extends StatelessWidget {
  const ReadyGoalTabs({super.key, required this.controller, this.selected});

  final ReadyController controller;

  /// Overrides the setup's goal, for frames that cannot show it.
  final DistanceGoal? selected;

  @override
  Widget build(BuildContext context) {
    final goals = controller.distanceGoals;
    if (goals.isEmpty) return const SizedBox.shrink();
    final current = selected ?? controller.setup.value.goal;
    return ReadyModeTabs(
      labels: [for (final goal in goals) ReadyCopy.goalLabel(goal)],
      selectedIndex: goals.indexOf(current),
      onSelected: (index) => controller.setDistanceGoal(goals[index]),
    );
  }
}

/// A row of equal segments in the goal tabs' card.
class ReadyModeTabs extends StatelessWidget {
  const ReadyModeTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 42,
      padding: const EdgeInsets.all(TdSize.sp4),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Row(
        spacing: TdSize.sp3,
        children: [
          for (var index = 0; index < labels.length; index++)
            Expanded(
              child: _Segment(
                label: labels[index],
                selected: index == selectedIndex,
                onTap: () => onSelected(index),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: selected ? null : onTap,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? colors.ink : null,
          borderRadius: BorderRadius.circular(TdSize.rMd),
        ),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwBold,
            color: selected ? colors.card : colors.mut,
            height: 15 / TdSize.fsSm,
          ),
        ),
      ),
    );
  }
}
