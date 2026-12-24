// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/profile_edit/controllers/profile_edit_controller.dart';
import 'package:heliolytics/modules/profile_edit/views/profile_edit_copy.dart';
import 'package:heliolytics/modules/profile_edit/views/profile_edit_form.dart';

/// You & settings › Profile edit: the optional profile fields and the
/// phone-then-cloud save.
class ProfileEditView extends GetView<ProfileEditController> {
  const ProfileEditView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdScreen(
      child: Obx(() {
        final state = controller.state;
        if (state == ProfileEditState.loadFailed) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              const TdBackBar(title: ProfileEditCopy.title),
              TdLoadFailed(
                caption: ProfileEditCopy.caption,
                title: ProfileEditCopy.noProfile,
                message: ProfileEditCopy.loadFailed,
                tryAgainLabel: ProfileEditCopy.tryAgain,
                onTryAgain: controller.load,
              ),
              const ProfileExtrasRow(),
            ],
          );
        }
        final loading = controller.loadStatus.value == LoadStatus.loading;
        final page = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            Builder(
              builder: (context) => TdBackBar(
                title: ProfileEditCopy.title,
                onBack: () => TdDiscardScope.leave(context),
              ),
            ),
            if (state == ProfileEditState.offline)
              TdBanner(
                icon: TdIcons.cloudOff,
                title: ProfileEditCopy.offlineTitle,
                subtitle: ProfileEditCopy.offlineSub,
                actionLabel: ProfileEditCopy.retry,
                onAction: controller.load,
                size: TdBannerSize.offline,
              ),
            _Hero(
              controller: controller,
              empty: state == ProfileEditState.empty,
            ),
            const TdHandNote(ProfileEditCopy.note),
            IgnorePointer(
              ignoring: loading,
              child: ProfileEditForm(controller: controller),
            ),
            const ProfileExtrasRow(),
            const Spacer(),
            if (state == ProfileEditState.cloudSaveFailed)
              TdBanner(
                icon: TdIcons.cloudOff,
                title: ProfileEditCopy.savedOnDevice,
                subtitle:
                    controller.saveError.value?.message ??
                    ProfileEditCopy.cloudSaveFailed,
                actionLabel: ProfileEditCopy.retry,
                onAction: controller.retryCloud,
                radius: TdSize.r22,
                actionColor: colors.acOnInk,
              ),
            if (controller.phoneSaveFailed.value)
              TdBanner(
                icon: TdIcons.triangleAlert,
                title: ProfileEditCopy.notSaved,
                subtitle: ProfileEditCopy.phoneSaveFailed,
                actionLabel: ProfileEditCopy.retry,
                onAction: controller.save,
                size: TdBannerSize.problem,
              ),
            TdButton(
              label: state == ProfileEditState.saving
                  ? ProfileEditCopy.saving
                  : ProfileEditCopy.save,
              icon: state == ProfileEditState.saving
                  ? TdIcons.loader
                  : TdIcons.check,
              disabled: state == ProfileEditState.empty,
              dimmed: state == ProfileEditState.offline,
              onPressed:
                  controller.canSave ||
                      state == ProfileEditState.saving ||
                      state == ProfileEditState.offline
                  ? controller.save
                  : null,
            ),
            if (state == ProfileEditState.saved)
              const TdToast(
                icon: TdIcons.check,
                label: ProfileEditCopy.savedToast,
              ),
          ],
        );
        return TdDiscardScope(dirty: controller.isDirty, child: page);
      }),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.empty});

  final ProfileEditController controller;
  final bool empty;

  static const double _avatarSize = 54;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp12,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp4,
            children: [
              Text(
                ProfileEditCopy.caption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  height: 14 / TdSize.fsCaption,
                  color: colors.mut,
                ),
              ),
              Text(
                ProfileEditCopy.heroTitle,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsNum36,
                  fontWeight: TdWeight.fwBold,
                  letterSpacing: -1.4,
                  height: 1,
                  color: colors.ink,
                ),
              ),
            ],
          ),
        ),
        Container(
          width: _avatarSize,
          height: _avatarSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: colors.ac, shape: BoxShape.circle),
          child: Text(
            controller.avatarInitials,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsValue,
              fontWeight: TdWeight.fwBold,
              color: empty ? colors.mut : colors.onac,
            ),
          ),
        ),
      ],
    );
  }
}
