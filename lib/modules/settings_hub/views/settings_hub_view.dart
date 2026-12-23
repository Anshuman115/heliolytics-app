// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/settings_hub/controllers/settings_hub_controller.dart';
import 'package:heliolytics/modules/settings_hub/views/settings_hub_card.dart';
import 'package:heliolytics/modules/settings_hub/views/settings_hub_copy.dart';
import 'package:heliolytics/modules/settings_hub/views/settings_hub_hero.dart';

/// You & settings › Settings: the five area rows and the number to fix.
class SettingsHubView extends GetView<SettingsHubController> {
  const SettingsHubView({super.key});

  @override
  Widget build(BuildContext context) {
    return TdScreen(
      child: Obx(() {
        final state = controller.pageState;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            const TdBackBar(title: SettingsHubCopy.title),
            if (state == SettingsHubPageState.offline)
              TdBanner(
                icon: TdIcons.cloudOff,
                title: SettingsHubCopy.offlineTitle,
                subtitle: SettingsHubCopy.offlineSub,
                actionLabel: SettingsHubCopy.retry,
                onAction: controller.load,
                size: TdBannerSize.problem,
              ),
            if (state == SettingsHubPageState.warning &&
                controller.preferencesFailed)
              TdBanner(
                icon: TdIcons.cloudOff,
                title: SettingsHubCopy.loadFailedTitle,
                subtitle: SettingsHubCopy.subPreferences,
                actionLabel: SettingsHubCopy.retry,
                onAction: controller.load,
                size: TdBannerSize.problem,
              ),
            SettingsHubHero(
              state: state,
              fixCount: controller.fixCount,
              preferencesFailed: controller.preferencesFailed,
              hasFolder: controller.backupStatus?.hasFolder ?? false,
            ),
            SettingsHubCard(controller: controller, state: state),
            const Spacer(),
            TdHandNote(_note(state)),
          ],
        );
      }),
    );
  }

  String _note(SettingsHubPageState state) => switch (state) {
    SettingsHubPageState.loading => SettingsHubCopy.noteLoading,
    SettingsHubPageState.offline => SettingsHubCopy.noteOffline,
    SettingsHubPageState.warning => SettingsHubCopy.noteFixes(
      controller.fixCount,
    ),
    SettingsHubPageState.list => SettingsHubCopy.noteAllSet,
  };
}
