// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/body/controllers/body_controller.dart';

/// The Body page's header: back, the day title, the calendar button and the
/// Energy and VO2 max entries.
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
          GestureDetector(
            behavior: HitTestBehavior.opaque,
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
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.card,
              shape: BoxShape.circle,
            ),
            child: Icon(TdIcons.calendar, size: 16, color: colors.ink),
          ),
          const _Entry(label: 'Energy'),
          const _Entry(label: 'VO2 max'),
        ],
      ),
    );
  }
}

/// A compact OpenPencil entry pill. Energy and VO2 max pages are not built yet, so
/// the pills are drawn without a destination.
class _Entry extends StatelessWidget {
  const _Entry({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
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
    );
  }
}
