// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/activity/controllers/activity_controller.dart';
import 'package:heliolytics/app/modules/activity/views/activity_copy.dart';

// OpenPencil sizes the empty pill by hand; the numbers are the export values.
const double _wordLetterSpacing = -2.4;

/// The unavailable state: the word, the explanation, the way back and the
/// note.
class ActivityUnavailableContent extends StatelessWidget {
  const ActivityUnavailableContent({super.key, required this.controller});

  final ActivityController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: TdSize.sp10,
          children: [
            Text(
              'Unavailable',
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsNum52,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                letterSpacing: _wordLetterSpacing,
                height: 66 / TdSize.fsNum52,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
            Text(
              'Activity data unavailable',
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwSemibold,
                color: colors.mut,
                height: 19 / TdSize.fsBodyLg,
              ),
            ),
            Text(
              "This activity isn't in the cache.",
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: colors.dim,
                height: 15 / TdSize.fsSm,
              ),
            ),
            _BackPill(onPressed: controller.openDay),
            const TdHandNote(ActivityCopy.nothingToOpen),
          ],
        ),
      ),
    );
  }
}

class _BackPill extends StatelessWidget {
  const _BackPill({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp16,
          vertical: TdSize.sp10,
        ),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: TdSize.sp6,
          children: [
            Icon(TdIcons.arrowLeft, size: TdSize.sp15, color: colors.ink),
            Text(
              'Back to day',
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
