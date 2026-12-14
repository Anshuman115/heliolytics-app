// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/preferences/controllers/preferences_controller.dart';
import 'package:heliolytics/app/modules/preferences/views/preferences_choices_card.dart';
import 'package:heliolytics/app/modules/preferences/views/preferences_copy.dart';
import 'package:heliolytics/app/modules/preferences/views/preferences_header.dart';
import 'package:heliolytics/app/modules/preferences/views/preferences_hero.dart';
import 'package:heliolytics/app/modules/preferences/views/preferences_rows_card.dart';
import 'package:heliolytics/app/modules/preferences/views/preferences_week_strip.dart';

/// You & settings › Preferences: the units, clock and week start chips, their
/// previews and the save.
class PreferencesView extends GetView<PreferencesController> {
  const PreferencesView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdScreen(
      child: Obx(() {
        final state = controller.pageState;
        final loading = state == PreferencesPageState.loading;
        if (state == PreferencesPageState.loadFailed) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              const PreferencesHeader(),
              TdLoadFailed(
                caption: PreferencesCopy.caption,
                title: PreferencesCopy.notLoaded,
                message: PreferencesCopy.loadFailed,
                tryAgainLabel: PreferencesCopy.tryAgain,
                onTryAgain: controller.load,
              ),
              PreferencesRowsCard(controller: controller, loading: false),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            const PreferencesHeader(),
            if (state == PreferencesPageState.offline)
              TdBanner(
                icon: TdIcons.cloudOff,
                title: PreferencesCopy.offlineTitle,
                subtitle: PreferencesCopy.offlineSub,
                actionLabel: PreferencesCopy.retry,
                onAction: controller.load,
                size: TdBannerSize.offline,
              ),
            if (state == PreferencesPageState.saveFailed)
              TdBanner(
                icon: TdIcons.cloudOff,
                title: PreferencesCopy.failedTitle,
                subtitle: PreferencesCopy.failedSub,
                actionLabel: PreferencesCopy.retry,
                onAction: controller.retry,
                size: TdBannerSize.problem,
              ),
            PreferencesHero(controller: controller, state: state),
            if (state == PreferencesPageState.weekStart)
              PreferencesWeekStrip(controller: controller),
            PreferencesChoicesCard(controller: controller, loading: loading),
            PreferencesRowsCard(controller: controller, loading: loading),
            const Spacer(),
            if (state == PreferencesPageState.saved) ...[
              TdToast(
                icon: TdIcons.check,
                label: PreferencesCopy.savedToast,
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
