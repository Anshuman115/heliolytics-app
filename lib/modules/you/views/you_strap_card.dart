// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/you/controllers/you_controller.dart';
import 'package:heliolytics/modules/you/views/you_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The strap row: the icon, its name, when it last synced, its battery and
/// the chevron into the strap screen.
class YouStrapCard extends StatelessWidget {
  const YouStrapCard({super.key, required this.controller});

  final YouController controller;

  static const double _tileSize = TdSize.sp32 + TdSize.sp2;
  static const double _iconSize = TdSize.sp18;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final name = controller.strapName.value;
    final syncedAt = controller.syncedAt.value;
    return TdTap(
      onTap: () async {
        await Get.toNamed<void>(Routes.strap);
        await controller.refreshDevice();
      },
      child: _card(context, colors, name, syncedAt),
    );
  }

  Widget _card(
    BuildContext context,
    TdColors colors,
    String? name,
    DateTime? syncedAt,
  ) {
    // Beside the largest text sizes the battery leaves the name no room.
    final stacked = tdStackedText(context);
    final battery = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: stacked
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
        Text(
          YouCopy.batteryPercent(controller.batteryPercent.value),
          maxLines: 1,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsBody,
            fontWeight: TdWeight.fwBold,
            height: TdSize.sp18 / TdSize.fsBody,
            color: colors.ink,
          ),
        ),
        Text(
          controller.batteryIsLastRead
              ? YouCopy.batteryLastRead
              : YouCopy.battery,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsTiny,
            height: TdSize.sp11 / TdSize.fsTiny,
            color: colors.mut,
          ),
        ),
      ],
    );
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp14,
        vertical: TdSize.sp11,
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Container(
            width: _tileSize,
            height: _tileSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.well,
              borderRadius: BorderRadius.circular(TdSize.rLg),
            ),
            child: Icon(TdIcons.watch, size: _iconSize, color: colors.ink),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name == null
                      ? YouCopy.strap
                      : YouCopy.strapName(name, controller.strapSuffix.value),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwBold,
                    height: 17 / TdSize.fsLabel,
                    color: colors.ink,
                  ),
                ),
                Text(
                  syncedAt == null
                      ? YouCopy.empty
                      : YouCopy.syncedLabel(syncedAt),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsXs,
                    height: TdSize.sp13 / TdSize.fsXs,
                    color: colors.mut,
                  ),
                ),
                if (stacked)
                  Padding(
                    padding: const EdgeInsets.only(top: TdSize.sp8),
                    child: battery,
                  ),
              ],
            ),
          ),
          if (!stacked) battery,
          Icon(TdIcons.chevronRight, size: TdSize.sp14, color: colors.dim),
        ],
      ),
    );
  }
}
