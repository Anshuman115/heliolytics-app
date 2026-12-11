// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/backup/controllers/backup_controller.dart';
import 'package:heliolytics/app/modules/backup/views/backup_copy.dart';

/// The folder sheet over the Backup page.
class BackupFolderSheet extends StatelessWidget {
  const BackupFolderSheet({super.key, required this.controller});

  final BackupController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.cancelFolderPicker,
            child: Container(color: colors.ink.withValues(alpha: 0.45)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            height: 376,
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp22,
              TdSize.sp14,
              TdSize.sp22,
              TdSize.sp20,
            ),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(TdSize.rCard),
                bottom: Radius.circular(TdSize.rScreen),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: TdGrabHandle(),
                ),
                const SizedBox(height: TdSize.sp12),
                Text(
                  BackupCopy.pickAFolder,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwMedium,
                    color: colors.mut,
                    letterSpacing: TdSize.lsCaps,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
                const SizedBox(height: TdSize.sp12),
                const _FolderRow(
                  icon: TdIcons.folder,
                  label: BackupCopy.documents,
                ),
                const _FolderRow(
                  icon: TdIcons.folderCheck,
                  label: BackupCopy.heliolytics,
                  picked: true,
                ),
                const _FolderRow(
                  icon: TdIcons.folder,
                  label: BackupCopy.downloads,
                ),
                const _FolderRow(
                  icon: TdIcons.folderPlus,
                  label: BackupCopy.newFolder,
                ),
                const Spacer(),
                TdButton(
                  label: BackupCopy.useThisFolder,
                  icon: TdIcons.check,
                  disabled: controller.usingFolder.value,
                  onPressed: controller.useFolder,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FolderRow extends StatelessWidget {
  const _FolderRow({
    required this.icon,
    required this.label,
    this.picked = false,
  });

  final IconData icon;
  final String label;
  final bool picked;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 42,
      child: Row(
        children: [
          Icon(icon, size: TdSize.sp20, color: colors.acx),
          const SizedBox(width: TdSize.sp12),
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwMedium,
              color: colors.ink,
              height: 19 / TdSize.fsBodyLg,
            ),
          ),
          const SizedBox(width: TdSize.sp12),
          Expanded(child: Container(height: 1, color: colors.line)),
          if (picked) ...[
            const SizedBox(width: TdSize.sp12),
            Container(
              width: TdSize.sp22,
              height: TdSize.sp22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.ac,
                shape: BoxShape.circle,
              ),
              child: Icon(TdIcons.check, size: 13, color: colors.onac),
            ),
          ],
        ],
      ),
    );
  }
}
