// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/profile_extras/views/profile_extras_copy.dart';

/// The Profile extras back bar: the round back button and the page title.
class ProfileExtrasHeader extends StatelessWidget {
  const ProfileExtrasHeader({super.key});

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
              ProfileExtrasCopy.title,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 22 / TdSize.fsTitle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
