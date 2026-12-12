// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_icon_button.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/app/modules/strap/views/strap_copy.dart';

/// The Strap page's back bar: back, the title and the Bluetooth action.
class StrapHeader extends StatelessWidget {
  const StrapHeader({super.key, this.title = StrapCopy.title});

  /// The page title; Sync details shares this bar.
  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp2,
        TdSize.sp4,
        TdSize.sp2,
        TdSize.sp2,
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          TdIconButton(
            icon: TdIcons.chevronLeft,
            onPressed: () => Get.back<void>(),
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 22 / TdSize.fsTitle,
              ),
            ),
          ),
          TdIconButton(
            icon: TdIcons.bluetooth,
            onPressed: () => Get.toNamed<void>(SetupWizard.first),
          ),
        ],
      ),
    );
  }
}
