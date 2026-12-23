// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/activity/views/activity_copy.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

/// The page's top row: the back button, the title and, on a workout, the edit
/// entry.
class ActivityBar extends StatelessWidget {
  const ActivityBar({
    super.key,
    required this.onBack,
    this.showEdit = false,
    this.onEdit,
  });

  final VoidCallback onBack;

  /// OpenPencil draws the pencil only on a workout with a recorded detail.
  final bool showEdit;

  /// Opens Edit workout for the workout on the page.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdBackBar(
      title: 'Activity',
      onBack: onBack,
      actions: [
        if (showEdit)
          TdTap(
            label: ActivityCopy.edit,
            onTap: onEdit,
            child: Container(
              width: TdSize.sp32,
              height: TdSize.sp32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(TdSize.rXl),
              ),
              child: Icon(TdIcons.pencil, size: TdSize.sp16, color: colors.ink),
            ),
          ),
      ],
    );
  }
}
