// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/you/views/you_copy.dart';

/// The two entries that leave the You page for their own screens.
class YouEntryPills extends StatelessWidget {
  const YouEntryPills({super.key, this.onGoals, required this.onHabitAge});

  final VoidCallback? onGoals;

  final VoidCallback onHabitAge;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: TdSize.sp8,
      runSpacing: TdSize.sp8,
      children: [
        TdPill(label: YouCopy.goals, tone: PillTone.well, onTap: onGoals),
        TdPill(label: YouCopy.habitAge, tone: PillTone.well, onTap: onHabitAge),
      ],
    );
  }
}
