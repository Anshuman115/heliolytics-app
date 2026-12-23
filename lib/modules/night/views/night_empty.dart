// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/modules/night/views/night_copy.dart';
import 'package:heliolytics/modules/night/views/night_style.dart';

/// The night with no session: the word, the dashes, and that nothing was
/// recorded. A day with a nap was worn, so it says only that.
class NightEmpty extends StatelessWidget {
  const NightEmpty({super.key, required this.controller});

  final NightController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final napOnly = controller.napSessions.isNotEmpty;
    return NightCard(
      gap: TdSize.sp14,
      children: [
        SizedBox(
          height: 15,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(NightCopy.caption, style: nightCaption(context)),
              Text(
                controller.title,
                style: nightSans(
                  size: TdSize.fsSm,
                  color: colors.mut,
                  height: 15 / TdSize.fsSm,
                ),
              ),
            ],
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            controller.nightAhead
                ? NightCopy.notYet
                : napOnly
                ? NightCopy.noNightSleep
                : NightCopy.noSleep,
            maxLines: 1,
            softWrap: false,
            style: nightSans(
              size: TdSize.fsNum44,
              weight: TdWeight.fwBold,
              color: colors.ink,
              letterSpacing: -1,
              height: 56 / TdSize.fsNum44,
            ),
          ),
        ),
        const NightDashes(count: 12, height: 8, radius: TdSize.rXs),
        if (!napOnly || controller.nightAhead)
          Text(
            controller.nightAhead
                ? NightCopy.showsAfterWake
                : NightCopy.noRecord,
            maxLines: 1,
            softWrap: false,
            style: nightSans(
              size: TdSize.fsLabel,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
      ],
    );
  }
}
