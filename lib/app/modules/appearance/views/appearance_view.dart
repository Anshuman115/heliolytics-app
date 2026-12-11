// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/appearance/controllers/appearance_controller.dart';
import 'package:heliolytics/app/modules/appearance/views/appearance_copy.dart';
import 'package:heliolytics/app/modules/appearance/views/appearance_header.dart';
import 'package:heliolytics/app/modules/appearance/views/appearance_hero.dart';
import 'package:heliolytics/app/modules/appearance/views/appearance_numbers_card.dart';
import 'package:heliolytics/app/modules/appearance/views/appearance_theme_card.dart';

/// You & settings › Appearance: the number style and the theme colour.
class AppearanceView extends GetView<AppearanceController> {
  const AppearanceView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdScreen(
      child: Obx(() {
        final saved = controller.saved.value;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            const AppearanceHeader(),
            AppearanceHero(controller: controller),
            AppearanceNumbersCard(controller: controller),
            AppearanceThemeCard(controller: controller),
            const Spacer(),
            if (saved) ...[
              TdToast(
                icon: TdIcons.check,
                label: AppearanceCopy.savedToast,
                iconColor: colors.acx,
              ),
              const SizedBox(height: 52),
            ],
          ],
        );
      }),
    );
  }
}
