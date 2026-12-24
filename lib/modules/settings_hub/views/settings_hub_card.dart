// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/settings_hub/controllers/settings_hub_controller.dart';
import 'package:heliolytics/modules/settings_hub/views/settings_hub_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/routes/release_hidden.dart';

/// The five area rows, in OpenPencil's order: Preferences, Data, Data dump, Help,
/// About.
class SettingsHubCard extends StatelessWidget {
  const SettingsHubCard({
    super.key,
    required this.controller,
    required this.state,
  });

  final SettingsHubController controller;
  final SettingsHubPageState state;

  /// Opens the Backup page, then reads the backup status again so the row
  /// shows what the backup just did.
  Future<void> _openBackup() async {
    await Get.toNamed<void>(Routes.backup);
    await controller.load();
  }

  /// Opens the Heart zones page, then reads the profile again so the row
  /// shows the zones that were just saved.
  Future<void> _openHrZones() async {
    await Get.toNamed<void>(Routes.hrZones);
    await controller.load();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final loading = state == SettingsHubPageState.loading;
    final offline = state == SettingsHubPageState.offline;
    final valueColor = offline ? colors.dim : colors.mut;
    final preferencesFailed =
        state == SettingsHubPageState.warning && controller.preferencesFailed;
    final dataWarning =
        state == SettingsHubPageState.warning && controller.dataNeedsFix;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp6,
        horizontal: TdSize.sp18,
      ),
      child: Column(
        children: [
          Obx(() {
            final summary = SettingsHubCopy.preferencesValue(
              units: controller.units,
              timeFormat: controller.timeFormat,
              weekStart: controller.weekStart,
            );
            return TdAreaRow(
              icon: TdIcons.slidersHorizontal,
              label: SettingsHubCopy.preferences,
              value: loading ? null : summary,
              valueColor: preferencesFailed ? colors.acx : valueColor,
              warning: preferencesFailed,
              loading: loading,
              skeletonWidth: 130,
              first: true,
              onTap: loading
                  ? null
                  : () => Get.toNamed<void>(Routes.preferences),
            );
          }),
          Obx(() {
            final zones = controller.hrZones.value;
            return TdAreaRow(
              icon: TdIcons.heartPulse,
              label: SettingsHubCopy.heartRateZones,
              value: loading
                  ? null
                  : SettingsHubCopy.heartRateZonesValue(zones),
              valueColor: valueColor,
              loading: loading,
              skeletonWidth: 100,
              onTap: loading ? null : () => _openHrZones(),
            );
          }),
          if (!releaseHidden(Routes.backup))
            TdAreaRow(
            icon: TdIcons.database,
            label: SettingsHubCopy.data,
            value: loading
                ? null
                : SettingsHubCopy.dataValue(
                    status: controller.backupStatus,
                    at: controller.backupLastRunAt,
                    now: controller.now,
                    saved: offline,
                  ),
            valueColor: dataWarning ? colors.acx : valueColor,
            warning: dataWarning,
            loading: loading,
            skeletonWidth: 100,
            onTap: loading ? null : () => _openBackup(),
          ),
          TdAreaRow(
            icon: TdIcons.database,
            label: SettingsHubCopy.dataDump,
            value: SettingsHubCopy.dataDumpValue,
            valueColor: valueColor,
            loading: loading,
            skeletonWidth: 150,
            onTap: loading
                ? null
                : () => Get.toNamed<void>(
                    Routes.dataDump,
                    arguments: DataDumpOrigin.settings,
                  ),
          ),
          TdAreaRow(
            icon: TdIcons.lifeBuoy,
            label: SettingsHubCopy.help,
            value: SettingsHubCopy.helpValue,
            valueColor: valueColor,
            loading: loading,
            skeletonWidth: 120,
            onTap: loading ? null : () => Get.toNamed<void>(Routes.help),
          ),
          TdAreaRow(
            icon: TdIcons.info,
            label: SettingsHubCopy.about,
            value: loading
                ? null
                : SettingsHubCopy.aboutValue(controller.version),
            valueColor: valueColor,
            loading: loading,
            skeletonWidth: 90,
            onTap: loading
                ? null
                : () => Get.toNamed<void>(Routes.settingsAbout),
          ),
        ],
      ),
    );
  }
}
