// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/auth_key/controllers/auth_key_controller.dart';
import 'package:heliolytics/modules/auth_key/views/auth_key_copy.dart';
import 'package:heliolytics/modules/auth_key/views/auth_key_header.dart';
import 'package:heliolytics/modules/auth_key/views/auth_key_key_block.dart';
import 'package:heliolytics/modules/zepp_sign_in/views/zepp_link_row.dart';
import 'package:heliolytics/modules/zepp_sign_in/views/zepp_sign_in_copy.dart';

/// You & settings › Auth key: the stored strap key, its validation and the
/// save that keeps it on this phone.
class AuthKeySettingsView extends GetView<AuthKeyController> {
  const AuthKeySettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Obx(
      () => TdDiscardScope(
        dirty:
            controller.draft.value.isNotEmpty &&
            controller.draft.value != controller.savedKey.value,
        child: _screen(context, colors),
      ),
    );
  }

  Widget _screen(BuildContext context, TdColors colors) {
    return TdScreen(
      child: Obx(() {
        final state = controller.state;
        final saving = state == AuthKeyPageState.saving;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            const AuthKeyHeader(),
            AuthKeyKeyBlock(controller: controller, state: state),
            ZeppLinkRow(
              enabled: controller.canSignInWithZepp,
              fetched: state == AuthKeyPageState.filledFromZepp,
              onKey: controller.fillFromZepp,
            ),
            TdHandNote(
              state == AuthKeyPageState.filledFromZepp
                  ? ZeppSignInCopy.filledNote
                  : AuthKeyCopy.note,
            ),
            Text(
              AuthKeyCopy.footnote,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 15 / TdSize.fsSm,
              ),
            ),
            const Spacer(),
            if (state == AuthKeyPageState.saveFailed)
              const TdBanner(
                icon: TdIcons.shieldAlert,
                title: AuthKeyCopy.failedTitle,
                subtitle: AuthKeyCopy.failedSubtitle,
                size: TdBannerSize.problemCard,
              ),
            TdButton(
              label: saving ? AuthKeyCopy.saving : AuthKeyCopy.save,
              icon: saving ? TdIcons.loader : TdIcons.check,
              disabled: !saving && !controller.canCommit,
              onPressed: () {
                FocusManager.instance.primaryFocus?.unfocus();
                unawaited(controller.save());
              },
            ),
            if (state == AuthKeyPageState.saved)
              TdToast(
                icon: TdIcons.check,
                label: AuthKeyCopy.savedToast,
                iconColor: colors.acx,
              ),
          ],
        );
      }),
    );
  }
}
