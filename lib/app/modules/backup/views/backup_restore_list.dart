// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/modules/backup/controllers/backup_controller.dart';
import 'package:heliolytics/app/modules/backup/views/backup_copy.dart';
import 'package:heliolytics/app/modules/backup/views/backup_header.dart';
import 'package:heliolytics/app/modules/backup/views/backup_hero.dart';

/// You and settings › Backup › Restore: the copies on this phone.
class BackupRestoreList extends StatelessWidget {
  const BackupRestoreList({super.key, required this.controller});

  final BackupController controller;

  /// OpenPencil draws four copies and the file entry.
  static const int listedCopies = 4;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final copies = controller.copies.take(listedCopies).toList();
    final picked = controller.pickingFile.value;
    return TdScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          const BackupHeader(title: BackupCopy.restoreTitle),
          BackupHero(
            word: '${controller.copies.length}',
            number: true,
            chip: BackupCopy.copies,
            sub: BackupCopy.subOnThisPhone,
          ),
          Container(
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
                for (final run in copies)
                  _CopyRow(run: run, controller: controller),
                _FileRow(controller: controller, disabled: picked),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CopyRow extends StatelessWidget {
  const _CopyRow({required this.run, required this.controller});

  final ExportRun run;
  final BackupController controller;

  @override
  Widget build(BuildContext context) {
    return _Row(
      icon: TdIcons.fileArchive,
      title: BackupCopy.copyTitle(run),
      sub: BackupCopy.copyLine(run),
      onTap: () => controller.selectCopy(run),
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({required this.controller, required this.disabled});

  final BackupController controller;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: disabled ? null : controller.selectFile,
      child: SizedBox(
        height: 64,
        child: Row(
          children: [
            Container(
              width: TdSize.sp40,
              height: TdSize.sp40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: BorderRadius.circular(TdSize.rToggle),
              ),
              child: Icon(
                TdIcons.folderOpen,
                size: TdSize.sp20,
                color: colors.acx,
              ),
            ),
            const SizedBox(width: TdSize.sp12),
            Expanded(
              child: Text(
                BackupCopy.fromFile,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.ink,
                  height: 19 / TdSize.fsBodyLg,
                ),
              ),
            ),
            Icon(
              TdIcons.chevronRight,
              size: TdSize.fsTitleSm,
              color: colors.dim,
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, this.title, this.sub, this.onTap});

  final IconData icon;
  final String? title;
  final String? sub;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 64,
        child: Row(
          children: [
            Container(
              width: TdSize.sp40,
              height: TdSize.sp40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: BorderRadius.circular(TdSize.rToggle),
              ),
              child: Icon(icon, size: TdSize.sp20, color: colors.acx),
            ),
            const SizedBox(width: TdSize.sp12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp2,
                children: [
                  if (title != null)
                    Text(
                      title!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsBodyLg,
                        fontWeight: TdWeight.fwMedium,
                        color: colors.ink,
                        height: 19 / TdSize.fsBodyLg,
                      ),
                    ),
                  if (sub != null)
                    Text(
                      sub!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
            Icon(
              TdIcons.chevronRight,
              size: TdSize.fsTitleSm,
              color: colors.dim,
            ),
          ],
        ),
      ),
    );
  }
}
