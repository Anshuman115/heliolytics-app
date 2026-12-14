// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/profile_extras/controllers/profile_extras_controller.dart';
import 'package:heliolytics/app/modules/profile_extras/views/profile_extras_activity_card.dart';
import 'package:heliolytics/app/modules/profile_extras/views/profile_extras_copy.dart';
import 'package:heliolytics/app/modules/profile_extras/views/profile_extras_header.dart';
import 'package:heliolytics/app/modules/profile_extras/views/profile_extras_hero.dart';
import 'package:heliolytics/app/modules/profile_extras/views/profile_extras_need_card.dart';
import 'package:heliolytics/app/modules/profile_extras/views/profile_extras_switches_card.dart';

/// You & settings › Profile extras: the usual activity, the beta blocker and
/// pregnancy switches, the sleep need and the save.
class ProfileExtrasView extends GetView<ProfileExtrasController> {
  const ProfileExtrasView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdScreen(
      child: Obx(() {
        final state = controller.state;
        if (state == ProfileExtrasState.failed) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              const ProfileExtrasHeader(),
              TdLoadFailed(
                caption: ProfileExtrasCopy.detailsCaption,
                title: ProfileExtrasCopy.notLoaded,
                message: ProfileExtrasCopy.loadFailed,
                tryAgainLabel: ProfileExtrasCopy.tryAgain,
                onTryAgain: controller.load,
              ),
            ],
          );
        }
        final loading = state == ProfileExtrasState.loading;
        final saved = state == ProfileExtrasState.saved;
        final saving = state == ProfileExtrasState.saving;
        final enabled = controller.canSave && !saved;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            const ProfileExtrasHeader(),
            if (state == ProfileExtrasState.offline)
              TdBanner(
                icon: TdIcons.cloudOff,
                title: ProfileExtrasCopy.offlineTitle,
                subtitle: ProfileExtrasCopy.offlineSub,
                actionLabel: ProfileExtrasCopy.retry,
                onAction: controller.load,
                size: TdBannerSize.offline,
              ),
            if (state == ProfileExtrasState.saveFailed)
              TdBanner(
                icon: TdIcons.cloudOff,
                title: ProfileExtrasCopy.failedTitle,
                subtitle: ProfileExtrasCopy.failedSub,
                actionLabel: ProfileExtrasCopy.retry,
                onAction: controller.retry,
                size: TdBannerSize.problem,
              ),
            ProfileExtrasHeroPanel(
              state: state,
              hero: controller.hero,
              level: controller.activityLevel.value,
              dirty: controller.isDirty,
            ),
            ProfileExtrasActivityCard(
              level: controller.activityLevel.value,
              loading: loading,
              onSelect: controller.selectActivityLevel,
            ),
            ProfileExtrasSwitchesCard(
              betaBlockers: controller.onBetaBlockers.value,
              pregnant: controller.pregnant.value,
              loading: loading,
              onBetaBlockers: controller.setBetaBlockers,
              onPregnant: controller.setPregnant,
            ),
            ProfileExtrasNeedCard(
              needMin: controller.needMin,
              fraction: controller.needFraction,
              isDefault: controller.needIsDefault,
              loading: loading,
              onDecrease: controller.decreaseNeed,
              onIncrease: controller.increaseNeed,
              onUseDefault: controller.useDefault,
            ),
            const Spacer(),
            if (saved) ...[
              TdToast(
                icon: TdIcons.check,
                label: ProfileExtrasCopy.savedToast,
                iconColor: colors.ac,
              ),
              const SizedBox(height: 50),
            ],
            TdButton(
              label: saving ? ProfileExtrasCopy.saving : ProfileExtrasCopy.save,
              icon: saving ? TdIcons.loader : TdIcons.check,
              disabled: !enabled && state != ProfileExtrasState.offline,
              dimmed: state == ProfileExtrasState.offline,
              onPressed: controller.save,
            ),
          ],
        );
      }),
    );
  }
}
