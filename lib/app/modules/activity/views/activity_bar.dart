// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

/// The page's top row: the back button, the title, the share entry and, on a
/// workout, the edit entry.
class ActivityBar extends StatelessWidget {
  const ActivityBar({super.key, required this.onBack, this.showEdit = false});

  final VoidCallback onBack;

  /// OpenPencil draws the pencil only on a workout with a recorded detail.
  final bool showEdit;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp2,
        TdSize.sp4,
        TdSize.sp2,
        TdSize.sp2,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: TdSize.sp10,
        children: [
          TdIconButton(icon: TdIcons.chevronLeft, onPressed: onBack),
          Expanded(
            child: Text(
              'Activity',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
              ),
            ),
          ),
          const TdIconButton(icon: TdIcons.share2),
          if (showEdit)
            Container(
              width: TdSize.sp32,
              height: TdSize.sp32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(TdSize.rXl),
              ),
              child: Icon(TdIcons.pencil, size: TdSize.sp16, color: colors.ink),
            ),
        ],
      ),
    );
  }
}
