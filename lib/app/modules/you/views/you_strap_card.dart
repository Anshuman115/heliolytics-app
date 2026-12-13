// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/you/controllers/you_controller.dart';
import 'package:heliolytics/app/modules/you/views/you_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Get.toNamed<void>(Routes.strap),
      child: _card(context, colors, name, syncedAt),
    );
  }

  Widget _card(
    BuildContext context,
    TdColors colors,
    String? name,
    DateTime? syncedAt,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp14,
        vertical: TdSize.sp11,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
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
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name == null
                    ? YouCopy.empty
                    : YouCopy.strapName(name, controller.strapSuffix.value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  height: TdSize.sp13 / TdSize.fsXs,
                  color: colors.mut,
                ),
              ),
            ],
          ),
          const Spacer(),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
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
                YouCopy.battery,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTiny,
                  height: TdSize.sp11 / TdSize.fsTiny,
                  color: colors.mut,
                ),
              ),
            ],
          ),
          Icon(TdIcons.chevronRight, size: TdSize.sp14, color: colors.dim),
        ],
      ),
    );
  }
}
