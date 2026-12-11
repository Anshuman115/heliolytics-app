// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_toggle.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/app/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/app/modules/strap/views/strap_copy.dart';

/// The SpO2 settings card: all-day toggle, low-alert segment and the caption
/// for what the strap reported.
class StrapSpo2Card extends StatelessWidget {
  const StrapSpo2Card({super.key, required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final state = controller.state;
    final caption = StrapCopy.healthCaption(
      state,
      controller.healthCaption,
      controller.lowAlertChoice,
      controller.lowAlertReported,
    );
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp11,
        children: [
          SizedBox(
            height: 26,
            child: Row(
              children: [
                Icon(TdIcons.droplet, size: TdSize.sp16, color: colors.acx),
                const SizedBox(width: TdSize.sp6),
                Text(
                  StrapCopy.allDaySpo2,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                const Spacer(),
                TdToggle(
                  value: controller.allDayChoice,
                  onChanged: controller.setAllDay,
                ),
              ],
            ),
          ),
          SizedBox(
            height: 14,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  StrapCopy.lowSpo2Alert,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
                Text(
                  StrapCopy.threshold(
                    controller.thresholdValue,
                    controller.lowAlertChoice,
                  ),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsXs,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 13 / TdSize.fsXs,
                  ),
                ),
              ],
            ),
          ),
          _Segment(controller: controller),
          SizedBox(
            height: 14,
            child: caption == null
                ? const SizedBox.shrink()
                : Row(
                    spacing: TdSize.sp6,
                    children: [
                      if (state == StrapPageState.statusUnavailable ||
                          controller.healthCaption ==
                              StrapHealthCaption.neverRead)
                        Icon(TdIcons.info, size: 13, color: colors.acx),
                      Expanded(
                        child: Text(
                          caption,
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsCaption,
                            fontWeight: TdWeight.fwRegular,
                            color: colors.mut,
                            height: 14 / TdSize.fsCaption,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({required this.controller});

  final StrapController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 36,
      padding: const EdgeInsets.all(TdSize.sp4),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Row(
        spacing: TdSize.sp4,
        children: [
          for (final value in strapHealthLowAlertChoices)
            Expanded(
              child: _SegmentChoice(
                label: StrapCopy.thresholdChoice(value),
                selected: value == controller.lowAlertChoice,
                onTap: value == controller.lowAlertChoice
                    ? null
                    : () => controller.setLowAlert(value),
              ),
            ),
        ],
      ),
    );
  }
}

class _SegmentChoice extends StatelessWidget {
  const _SegmentChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? colors.ink : null,
          borderRadius: BorderRadius.circular(TdSize.rMd),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            fontWeight: TdWeight.fwBold,
            color: selected ? colors.bg : colors.mut,
            height: 17 / TdSize.fsLabel,
          ),
        ),
      ),
    );
  }
}
