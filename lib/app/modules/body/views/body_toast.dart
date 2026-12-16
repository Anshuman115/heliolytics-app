// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/app/modules/body/views/body_copy.dart';

/// The dark bar OpenPencil shows when live heart rate fails to start or the strap
/// drops.
class BodyToast extends StatelessWidget {
  const BodyToast({super.key, required this.state});

  final BodyPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final lost = state == BodyPageState.strapLost;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp14,
        vertical: TdSize.sp11,
      ),
      decoration: BoxDecoration(
        color: colors.ink,
        borderRadius: BorderRadius.circular(TdSize.rXl),
      ),
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(
            lost ? TdIcons.unplug : TdIcons.heartOff,
            size: 16,
            color: colors.ac,
          ),
          Expanded(
            child: Text(
              lost ? BodyCopy.liveStopped : BodyCopy.liveCouldNotStart,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwBold,
                color: colors.bg,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
