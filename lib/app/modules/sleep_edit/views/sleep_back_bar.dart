// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

/// The 42 px title bar of the Sleep edit screens: back, then the screen name.
class SleepBackBar extends StatelessWidget {
  const SleepBackBar({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 42,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp2,
          TdSize.sp4,
          TdSize.sp2,
          TdSize.sp2,
        ),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            TdIconButton(icon: TdIcons.chevronLeft, onPressed: Get.back<void>),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTitle,
                  fontWeight: TdWeight.fwBold,
                  height: 22 / TdSize.fsTitle,
                  color: colors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
