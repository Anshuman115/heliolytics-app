// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/you/views/you_copy.dart';

/// The two entries that leave the You page for their own screens.
class YouEntryPills extends StatelessWidget {
  const YouEntryPills({super.key, this.onGoals, this.onHabitAge});

  final VoidCallback? onGoals;

  /// Opens Habit Age; null draws no pill.
  final VoidCallback? onHabitAge;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: TdSize.sp8,
      children: [
        TdPill(label: YouCopy.goals, tone: PillTone.well, onTap: onGoals),
        if (onHabitAge != null)
          TdPill(
            label: YouCopy.habitAge,
            tone: PillTone.well,
            onTap: onHabitAge,
          ),
      ],
    );
  }
}
