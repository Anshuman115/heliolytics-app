// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/modules/you/controllers/you_controller.dart';
import 'package:heliolytics/modules/you/views/you_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The settings list: band alerts, the server, the auth key and the three
/// read-only screens.
class YouMenuCard extends StatelessWidget {
  const YouMenuCard({super.key, required this.controller});

  final YouController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final band = _bandStatus(colors);
    // A key the strap refused needs the same page as a missing one.
    final keyProblem = controller.authKeySaved.value == false
        ? YouCopy.required
        : controller.authKeyRejected.value
        ? YouCopy.rejected
        : null;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp16,
        vertical: TdSize.sp2,
      ),
      child: Column(
        children: [
          TdListRow(
            icon: TdIcons.bell,
            label: YouCopy.bandAlerts,
            value: band.text,
            valueDotColor: band.dot,
            valueDotOutlined: band.outlined,
            first: true,
            minHeight: TdTap.minReach,
            onTap: () => Get.toNamed<void>(Routes.bandAlerts),
          ),
          Obx(() {
            final signedOut =
                controller.server.status.value != ServerStatus.signedIn;
            return TdListRow(
              icon: TdIcons.server,
              label: YouCopy.server,
              minHeight: TdTap.minReach,
              value: signedOut ? null : YouCopy.signedIn,
              valueWidget: signedOut
                  ? TdPill(
                      label: YouCopy.signedOut,
                      tone: PillTone.well,
                      size: PillSize.status,
                      dotColor: colors.acx,
                    )
                  : null,
              onTap: () => Get.toNamed<void>(Routes.server),
            );
          }),
          TdListRow(
            icon: TdIcons.keyRound,
            label: YouCopy.authKey,
            minHeight: TdTap.minReach,
            value: keyProblem == null ? _keyText : null,
            valueWidget: keyProblem != null
                ? TdPill(
                    label: keyProblem,
                    tone: PillTone.well,
                    size: PillSize.status,
                    dotColor: colors.acx,
                  )
                : null,
            onTap: () async {
              await Get.toNamed<void>(Routes.authKey);
              await controller.refreshDevice();
            },
          ),
          Obx(() => _aiRow(colors)),
          TdListRow(
            icon: TdIcons.stethoscope,
            label: YouCopy.diagnostics,
            minHeight: TdTap.minReach,
            onTap: () => Get.toNamed<void>(Routes.settingsDiagnostics),
          ),
          TdListRow(
            icon: TdIcons.scrollText,
            label: YouCopy.logs,
            minHeight: TdTap.minReach,
            onTap: () => Get.toNamed<void>(Routes.settingsLogs),
          ),
          Obx(() {
            final version = controller.availableVersion;
            return TdListRow(
              icon: TdIcons.info,
              label: YouCopy.about,
              minHeight: TdTap.minReach,
              value: version == null
                  ? null
                  : YouCopy.updateAvailable(version),
              onTap: () => Get.toNamed<void>(Routes.settingsAbout),
            );
          }),
        ],
      ),
    );
  }

  Widget _aiRow(TdColors colors) {
    final settings = controller.ai;
    final attention = settings?.needsAttention ?? false;
    final model = settings?.model;
    return TdListRow(
      icon: TdIcons.sparkles,
      label: YouCopy.ai,
      valueWidget: settings == null
          ? null
          : attention
          ? TdPill(
              label: YouCopy.aiAttention,
              tone: PillTone.well,
              size: PillSize.status,
              dotColor: colors.acx,
            )
          // A model name can be longer than the row.
          : ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Text(
                model == null || !settings.configured
                    ? YouCopy.aiNotSetUp
                    : settings.enabled
                    ? YouCopy.aiModel(model)
                    : YouCopy.aiOff,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  color: colors.mut,
                ),
              ),
            ),
      onTap: () => Get.toNamed<void>(Routes.aiSettings),
    );
  }

  String get _keyText => switch (controller.authKeySaved.value) {
    true => YouCopy.saved,
    false => YouCopy.required,
    null => controller.deviceRead.value ? YouCopy.notLoaded : YouCopy.empty,
  };

  ({String text, Color? dot, bool outlined}) _bandStatus(TdColors colors) {
    return switch (controller.bandAlertsStatus) {
      YouBandAlertsStatus.forwarding => (
        text: YouCopy.forwarding,
        dot: colors.dg,
        outlined: false,
      ),
      YouBandAlertsStatus.connecting => (
        text: YouCopy.connecting,
        dot: colors.ac,
        outlined: false,
      ),
      YouBandAlertsStatus.setupRequired => (
        text: YouCopy.setupRequired,
        dot: colors.acx,
        outlined: false,
      ),
      YouBandAlertsStatus.off => (
        text: YouCopy.off,
        dot: colors.dl,
        outlined: false,
      ),
      YouBandAlertsStatus.paused => (
        text: YouCopy.paused,
        dot: colors.ac,
        outlined: false,
      ),
      YouBandAlertsStatus.disconnected => (
        text: YouCopy.disconnected,
        dot: colors.df,
        outlined: true,
      ),
      YouBandAlertsStatus.unknown => (
        text: YouCopy.empty,
        dot: null,
        outlined: false,
      ),
    };
  }
}
