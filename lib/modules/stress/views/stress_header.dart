// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/stress/controllers/stress_controller.dart';
import 'package:heliolytics/modules/stress/views/stress_copy.dart';

/// The Stress page's header: back, the day title and the info button.
class StressHeader extends StatelessWidget {
  const StressHeader({super.key, required this.controller});

  final StressController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final battery = controller.batteryPercent.value;
    final caption = battery == null
        ? controller.title
        : '${controller.title}${StressCopy.separator}$battery${StressCopy.percent}';
    return Padding(
      padding: const EdgeInsets.only(
        left: TdSize.sp4,
        right: TdSize.sp4,
        top: TdSize.sp2,
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          _CircleButton(
            icon: TdIcons.chevronLeft,
            label: StressCopy.back,
            size: 17,
            onTap: Get.back<void>,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  StressCopy.title,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsTitle,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 22 / TdSize.fsTitle,
                  ),
                ),
                Text(
                  caption,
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
          _CircleButton(
            icon: TdIcons.info,
            label: StressCopy.about,
            size: 16,
            onTap: controller.openInfo,
          ),
        ],
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.size,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      label: label,
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: colors.card, shape: BoxShape.circle),
        child: Icon(icon, size: size, color: colors.ink),
      ),
    );
  }
}
