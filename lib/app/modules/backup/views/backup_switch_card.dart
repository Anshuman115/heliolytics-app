// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/backup/controllers/backup_controller.dart';
import 'package:heliolytics/app/modules/backup/views/backup_copy.dart';

/// The daily backup card: the switch row over the folder row.
class BackupSwitchCard extends StatelessWidget {
  const BackupSwitchCard({
    super.key,
    required this.controller,
    this.folderWarning = false,
  });

  final BackupController controller;

  /// Draws the folder in the accent colour, for a folder that is gone.
  final bool folderWarning;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final folder = controller.folder;
    final hasFolder = controller.hasFolder;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp4,
        horizontal: TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 60,
            child: Row(
              children: [
                Icon(TdIcons.archive, size: TdSize.sp20, color: colors.acx),
                const SizedBox(width: TdSize.sp12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: TdSize.sp2,
                    children: [
                      Text(
                        BackupCopy.dailyTitle,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsBodyLg,
                          fontWeight: TdWeight.fwBold,
                          color: colors.ink,
                          height: 19 / TdSize.fsBodyLg,
                        ),
                      ),
                      Text(
                        BackupCopy.dailySub,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsSm,
                          fontWeight: TdWeight.fwRegular,
                          color: colors.mut,
                          height: 15 / TdSize.fsSm,
                        ),
                      ),
                    ],
                  ),
                ),
                TdToggle(
                  value: controller.daily,
                  onChanged: controller.settingDaily.value
                      ? null
                      : controller.setDaily,
                ),
              ],
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.openFolderPicker,
            child: SizedBox(
              height: 59,
              child: Row(
                children: [
                  Icon(TdIcons.folder, size: TdSize.sp20, color: colors.acx),
                  const SizedBox(width: TdSize.sp12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: TdSize.sp2,
                      children: [
                        Text(
                          BackupCopy.folder,
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsSm,
                            fontWeight: TdWeight.fwRegular,
                            color: colors.mut,
                            height: 15 / TdSize.fsSm,
                          ),
                        ),
                        Text(
                          hasFolder ? folder! : BackupCopy.notSet,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsBody,
                            fontWeight: TdWeight.fwMedium,
                            color: hasFolder && !folderWarning
                                ? colors.ink
                                : colors.acx,
                            height: 18 / TdSize.fsBody,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TdPill(
                    label: hasFolder ? BackupCopy.change : BackupCopy.pick,
                    tone: PillTone.well,
                    size: PillSize.regular,
                    onTap: controller.usingFolder.value
                        ? null
                        : controller.openFolderPicker,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
