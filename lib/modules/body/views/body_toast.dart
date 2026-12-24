// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/modules/body/views/body_copy.dart';

/// The dark bar OpenPencil shows when live heart rate fails to start or the strap
/// drops.
class BodyToast extends StatelessWidget {
  const BodyToast({super.key, required this.state, this.reason});

  final BodyPageState state;

  /// Why live heart rate is off, as the service says it.
  final String? reason;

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
            color: colors.acOnInk,
          ),
          Expanded(
            child: Text(
              switch (reason) {
                liveHrLostMessage => BodyCopy.liveStopped,
                liveHrStartFailedMessage => BodyCopy.liveCouldNotStart,
                final String said => said,
                null => lost ? BodyCopy.liveStopped : BodyCopy.liveCouldNotStart,
              },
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
