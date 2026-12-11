// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/cloud_api/controllers/cloud_api_controller.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_copy.dart';

/// The bottom buttons: Test connection and Save, or Try again after a failed
/// load.
class CloudApiActions extends StatelessWidget {
  const CloudApiActions({
    super.key,
    required this.controller,
    required this.state,
  });

  final CloudApiController controller;
  final CloudApiPageState state;

  @override
  Widget build(BuildContext context) {
    if (state == CloudApiPageState.loadFailed) {
      return TdButton(
        label: CloudApiCopy.tryAgain,
        icon: TdIcons.refreshCw,
        onPressed: controller.load,
      );
    }
    final loading = state == CloudApiPageState.loading;
    final testing = state == CloudApiPageState.testing;
    final saving = state == CloudApiPageState.saving;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TdButton(
          label: testing ? CloudApiCopy.testing : CloudApiCopy.testConnection,
          icon: testing ? TdIcons.loader : TdIcons.link,
          kind: ButtonKind.secondary,
          disabled: loading,
          onPressed: controller.test,
        ),
        TdButton(
          label: saving ? CloudApiCopy.saving : CloudApiCopy.save,
          icon: saving ? TdIcons.loader : TdIcons.check,
          disabled: loading,
          onPressed: controller.save,
        ),
      ],
    );
  }
}

/// The toast under the buttons after a save, or the same pill with the error
/// icon when the save failed.
class CloudApiToast extends StatelessWidget {
  const CloudApiToast({super.key, required this.controller});

  final CloudApiController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return switch (controller.saveStatus.value) {
      CloudApiSaveStatus.saved => TdToast(
        icon: TdIcons.check,
        label: CloudApiCopy.savedToast,
        iconColor: colors.acx,
      ),
      CloudApiSaveStatus.failed => TdToast(
        icon: TdIcons.triangleAlert,
        label: CloudApiCopy.saveFailedToast,
        iconColor: colors.acx,
      ),
      CloudApiSaveStatus.idle ||
      CloudApiSaveStatus.saving => const SizedBox.shrink(),
    };
  }
}
