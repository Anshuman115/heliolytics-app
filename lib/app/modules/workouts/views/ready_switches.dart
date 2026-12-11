// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_copy.dart';

/// The Outdoor and Ask to end switches, in one card.
class ReadySwitches extends StatelessWidget {
  const ReadySwitches({
    super.key,
    required this.controller,
    this.showOutdoor = true,
    this.outdoorSub = ReadyCopy.outdoorSub,
  });

  final ReadyController controller;
  final bool showOutdoor;
  final String outdoorSub;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final setup = controller.setup.value;
    final outdoor = showOutdoor && controller.sport.gps;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp18,
        vertical: TdSize.sp4,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        children: [
          if (outdoor)
            ReadySwitchRow(
              icon: TdIcons.mapPin,
              label: ReadyCopy.outdoor,
              sub: outdoorSub,
              value: setup.outdoor,
              onChanged: controller.toggleOutdoor,
            ),
          ReadySwitchRow(
            icon: TdIcons.hand,
            label: ReadyCopy.askToEnd,
            sub: ReadyCopy.askToEndSub,
            value: setup.askToEnd,
            onChanged: controller.toggleAskToEnd,
            topBorder: outdoor,
          ),
        ],
      ),
    );
  }
}

class ReadySwitchRow extends StatelessWidget {
  const ReadySwitchRow({
    super.key,
    required this.icon,
    required this.label,
    required this.sub,
    required this.value,
    required this.onChanged,
    this.topBorder = false,
  });

  final IconData icon;
  final String label;
  final String sub;
  final bool value;
  final VoidCallback onChanged;
  final bool topBorder;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 51,
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp8),
      decoration: topBorder
          ? BoxDecoration(
              border: Border(top: BorderSide(color: colors.line, width: 1)),
            )
          : null,
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Icon(icon, size: 18, color: colors.acx),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp1,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwSemibold,
                    color: colors.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                Text(
                  sub,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
              ],
            ),
          ),
          TdToggle(value: value, onChanged: (_) => onChanged()),
        ],
      ),
    );
  }
}
