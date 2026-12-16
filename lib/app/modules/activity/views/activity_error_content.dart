// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/activity/controllers/activity_controller.dart';
import 'package:heliolytics/app/modules/activity/views/activity_copy.dart';
import 'package:heliolytics/app/modules/activity/views/activity_parts.dart';

// OpenPencil sizes the ghost skeleton bars by hand; the numbers are the export
// values.
const double _ghostShort = 76;
const double _ghostTall = 210;
const double _ghostHalf = 130;

/// The error state: the retry card and a ghost card under it.
class ActivityErrorContent extends StatelessWidget {
  const ActivityErrorContent({super.key, required this.controller});

  final ActivityController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            Container(
              padding: const EdgeInsets.all(TdSize.sp20),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(TdSize.rCard),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp12,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: TdSize.sp40 + TdSize.sp4,
                      height: TdSize.sp40 + TdSize.sp4,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.ac,
                        borderRadius: BorderRadius.circular(TdSize.rTile),
                      ),
                      child: Icon(
                        TdIcons.cloudOff,
                        size: TdSize.sp22,
                        color: colors.onac,
                      ),
                    ),
                  ),
                  Text(
                    "Activity didn't load",
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsHand,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      height: 31 / TdSize.fsHand,
                    ),
                  ),
                  Text(
                    "The API didn't answer. Try again.",
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsLabel,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                      height: 18 / TdSize.fsLabel,
                    ),
                  ),
                  TdButton(
                    label: 'Try again',
                    icon: TdIcons.refreshCw,
                    onPressed: controller.load,
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: TdSize.sp18,
                vertical: TdSize.sp16,
              ),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(TdSize.rCard),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp10,
                children: [
                  ActivitySkeletonBar(width: _ghostShort, height: TdSize.sp10),
                  ActivitySkeletonBar(width: _ghostTall, height: TdSize.sp22),
                  ActivitySkeletonBar(width: _ghostHalf, height: TdSize.sp10),
                ],
              ),
            ),
            const TdHandNote(ActivityCopy.nothingToShowYet),
          ],
        ),
      ),
    );
  }
}
