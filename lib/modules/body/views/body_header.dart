// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/modules/body/views/body_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/routes/release_hidden.dart';

/// The Body page's header: back, the day title and the Energy and VO2 max
/// entries.
class BodyHeader extends StatelessWidget {
  const BodyHeader({super.key, required this.controller});

  final BodyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final battery = controller.batteryPercent.value;
    final caption = battery == null
        ? controller.title
        : '${controller.title} \u00b7 $battery%';
    return Padding(
      padding: const EdgeInsets.only(
        left: TdSize.sp4,
        right: TdSize.sp4,
        top: TdSize.sp2,
      ),
        child: Row(
        spacing: TdSize.sp10,
        children: [
          TdTap(
            label: BodyCopy.back,
            onTap: Get.back<void>,
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.card,
                shape: BoxShape.circle,
              ),
              child: Icon(
                TdIcons.chevronLeft,
                size: 17,
                color: colors.ink,
              ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Body',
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
          if (!releaseHidden(Routes.healthEnergy))
            _Entry(
              label: 'Energy',
              onTap: () => Get.toNamed<void>(Routes.energy(controller.dayKey)),
            ),
          if (!releaseHidden(Routes.healthVo2Max))
            _Entry(
              label: 'VO2 max',
              onTap: () => Get.toNamed<void>(Routes.vo2Max(controller.dayKey)),
            ),
        ],
      ),
    );
  }
}

/// A compact OpenPencil entry pill.
class _Entry extends StatelessWidget {
  const _Entry({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp5,
          vertical: TdSize.sp6,
        ),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwBold,
            color: colors.ink,
            height: 15 / TdSize.fsSm,
          ),
        ),
      ),
    );
  }
}
