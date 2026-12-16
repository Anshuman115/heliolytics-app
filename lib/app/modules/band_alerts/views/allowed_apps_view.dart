// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/band_alerts_config.dart';
import 'package:heliolytics/app/modules/band_alerts/controllers/band_alerts_controller.dart';
import 'package:heliolytics/app/modules/band_alerts/views/band_alerts_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Strap › Allowed apps: the suggested apps OpenPencil lists, with the wave that
/// belongs to each one.
class AllowedAppsView extends GetView<BandAlertsController> {
  const AllowedAppsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.appsState;
      final note = BandAlertsCopy.appsHandNote(state);
      return TdScreen(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            _BackBar(),
            _Hero(controller: controller, state: state),
            _SuggestedHead(controller: controller),
            _SuggestedCard(controller: controller),
            if (note.isNotEmpty) TdHandNote(note),
          ],
        ),
      );
    });
  }
}

/// The back bar with the sliders entry OpenPencil draws.
class _BackBar extends StatelessWidget {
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
              BandAlertsCopy.appsTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 22 / TdSize.fsTitle,
              ),
            ),
          ),
          const TdIconButton(icon: TdIcons.slidersHorizontal),
        ],
      ),
    );
  }
}

/// The count hero: the selected count over the / 8 apps chip.
class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final BandAlertsController controller;
  final AllowedAppsState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final count = controller.selectedApps;
    final chip = state == AllowedAppsState.none
        ? TdPill(
            label: '/ 8 apps',
            icon: TdIcons.bellOff,
            tone: PillTone.well,
            labelColor: colors.mut,
          )
        : const TdPill(label: '/ 8 apps', icon: TdIcons.bell);
    final subtitle = switch (state) {
      AllowedAppsState.none => BandAlertsCopy.onlyChosenAppsBuzz,
      AllowedAppsState.some => BandAlertsCopy.selectedNames(controller),
      AllowedAppsState.all => BandAlertsCopy.everySuggestedAppBuzzes,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp4, TdSize.sp6, TdSize.sp4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp5,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp10,
            children: [
              Text(
                '$count',
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsNum84,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 1,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: TdSize.sp4),
                child: chip,
              ),
            ],
          ),
          Text(
            subtitle,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 18 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }
}

/// The SUGGESTED caption row over the card.
class _SuggestedHead extends StatelessWidget {
  const _SuggestedHead({required this.controller});

  final BandAlertsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp4, TdSize.sp4, TdSize.sp4, 0),
      child: Row(
        children: [
          Text(
            BandAlertsCopy.suggested,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwBold,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          const Spacer(),
          Text(
            '${controller.selectedApps}/${bandAlertsSuggestedApps.length}',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
        ],
      ),
    );
  }
}

/// The card holding one row per suggested app.
class _SuggestedCard extends StatelessWidget {
  const _SuggestedCard({required this.controller});

  final BandAlertsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp4,
        horizontal: TdSize.sp16,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final entry in bandAlertsSuggestedApps.entries)
            _AppRow(
              packageId: entry.key,
              label: entry.value,
              selected: controller.isSelected(entry.key),
              onTap: () => controller.togglePackage(
                entry.key,
                !controller.isSelected(entry.key),
              ),
              onWaveTap: () => Get.toNamed<void>(
                Routes.bandAlertAppPattern,
                arguments: entry.key,
              ),
            ),
        ],
      ),
    );
  }
}

/// One suggested app row: its check, its badge, its name and its wave. The
/// wave opens that app's pattern page.
class _AppRow extends StatelessWidget {
  const _AppRow({
    required this.packageId,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.onWaveTap,
  });

  final String packageId;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onWaveTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp9),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            if (selected)
              Container(
                width: TdSize.sp22,
                height: TdSize.sp22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.ac,
                  shape: BoxShape.circle,
                ),
                child: Icon(TdIcons.check, size: 13, color: colors.onac),
              )
            else
              Container(
                width: TdSize.sp22,
                height: TdSize.sp22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.df),
                ),
              ),
            Container(
              width: TdSize.sp28,
              height: TdSize.sp28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: BorderRadius.circular(TdSize.r9),
              ),
              child: Text(
                label.isEmpty ? '' : label[0],
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
            ),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.ink,
                  height: 18 / TdSize.fsBody,
                ),
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onWaveTap,
              child: Container(
                width: TdSize.sp32 - TdSize.sp2,
                height: TdSize.sp32 - TdSize.sp2,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.well,
                  shape: BoxShape.circle,
                ),
                child: Icon(TdIcons.audioWaveform, size: 15, color: colors.acx),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
