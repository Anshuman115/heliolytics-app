// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/backup_schedule.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/modules/backup/controllers/backup_controller.dart';
import 'package:heliolytics/app/modules/backup/views/backup_confirm_dialog.dart';
import 'package:heliolytics/app/modules/backup/views/backup_copy.dart';
import 'package:heliolytics/app/modules/backup/views/backup_dots_card.dart';
import 'package:heliolytics/app/modules/backup/views/backup_folder_sheet.dart';
import 'package:heliolytics/app/modules/backup/views/backup_hero.dart';
import 'package:heliolytics/app/modules/backup/views/backup_restore_list.dart';
import 'package:heliolytics/app/modules/backup/views/backup_switch_card.dart';

/// You and settings › Backup: the daily copy, its folder, the 30-day history,
/// the restore list and the results.
class BackupView extends GetView<BackupController> {
  const BackupView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final restore = state == BackupPageState.restoreList;
      final confirming = state == BackupPageState.restoreConfirm;
      // The sheets sit outside TdScreen's Scaffold: the Material gives their text the theme's style instead of the debug underline.
      return Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            if (restore || confirming)
              BackupRestoreList(controller: controller)
            else
              TdScreen(
                child: state == BackupPageState.restored
                    ? _restored(context)
                    : _page(context, state),
              ),
            if (confirming) BackupConfirmDialog(controller: controller),
            if (state == BackupPageState.chooseFolder)
              BackupFolderSheet(controller: controller),
          ],
        ),
      );
    });
  }

  Widget _page(BuildContext context, BackupPageState state) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        const TdBackBar(title: BackupCopy.title),
        if (state == BackupPageState.failed)
          TdBanner(
            icon: TdIcons.triangleAlert,
            title: BackupCopy.bannerFailed,
            subtitle: BackupCopy.failureReason(controller.failure),
            actionLabel: BackupCopy.retry,
            onAction: controller.retry,
            size: TdBannerSize.problem,
          ),
        if (state == BackupPageState.offline)
          TdBanner(
            icon: TdIcons.cloudOff,
            title: BackupCopy.bannerOffline,
            subtitle: BackupCopy.bannerOfflineSub,
            actionLabel: BackupCopy.retry,
            onAction: controller.load,
            size: TdBannerSize.problem,
          ),
        if (controller.failedAction != null)
          TdBanner(
            icon: TdIcons.triangleAlert,
            title: BackupCopy.bannerAction,
            subtitle: BackupCopy.actionReason(
              controller.failedAction,
              controller.actionError,
              rollbackError: controller.scheduleRollbackError,
            ),
            actionLabel: BackupCopy.retry,
            onAction: controller.retryAction,
            size: TdBannerSize.problem,
          ),
        _hero(state),
        if (state == BackupPageState.done)
          _copyCard(context)
        else if (state != BackupPageState.running)
          BackupSwitchCard(
            controller: controller,
            folderWarning:
                state == BackupPageState.failed &&
                controller.failure == BackupFailure.folderMissing,
          ),
        _dots(state),
        const Spacer(),
        if (state == BackupPageState.running)
          const TdHandNote(BackupCopy.chargingNote),
        if (state == BackupPageState.done) ...[
          TdToast(
            icon: TdIcons.check,
            label: BackupCopy.toastBackedUp,
            iconColor: colors.acx,
          ),
          const SizedBox(height: 50),
        ],
        if (controller.savedCopy.value) ...[
          TdToast(
            icon: TdIcons.check,
            label: BackupCopy.toastBackedUp,
            iconColor: colors.acx,
          ),
          const SizedBox(height: 50),
        ],
        _actions(state),
      ],
    );
  }

  Widget _hero(BackupPageState state) {
    final now = controller.now;
    return switch (state) {
      BackupPageState.running => BackupHero(
        word: '${controller.percent}%',
        number: true,
        chip: BackupCopy.backingUp,
        sub: BackupCopy.packingTables(
          controller.packedTables,
          controller.tableCount,
        ),
      ),
      BackupPageState.done => BackupHero(
        word: BackupCopy.done,
        chip: BackupCopy.sizeExact(controller.lastCopyBytes),
        chipAccent: true,
        chipIcon: TdIcons.check,
        sub: BackupCopy.savedTo(controller.folder),
      ),
      BackupPageState.ready => BackupHero(
        word: BackupCopy.on,
        chip: BackupCopy.readyChip,
        sub: BackupCopy.savedTo(controller.folder),
      ),
      BackupPageState.failed => BackupHero(
        word: BackupCopy.failed,
        chip: controller.lastCopyAt == null
            ? BackupCopy.noCopyYet
            : BackupCopy.ago(controller.lastCopyAt!, now),
        sub: BackupCopy.subPickAgain,
      ),
      BackupPageState.offline => BackupHero(
        word: BackupCopy.waiting,
        chip: BackupCopy.nextChip(controller.dailyHour),
        sub: BackupCopy.lastCopy(controller.lastCopyAt, now),
      ),
      BackupPageState.firstUse => const BackupHero(
        word: BackupCopy.off,
        chip: BackupCopy.noCopyYet,
        sub: BackupCopy.subFirstUse,
      ),
      BackupPageState.chooseFolder => BackupHero(
        word: BackupCopy.on,
        chip: BackupCopy.dailyChip(controller.dailyHour),
        sub: BackupCopy.subPickWhere,
      ),
      _ => BackupHero(
        word: BackupCopy.on,
        chip: BackupCopy.dailyChip(controller.dailyHour),
        sub: BackupCopy.lastCopy(
          controller.lastCopyAt,
          now,
          sizeBytes: controller.lastCopyBytes,
        ),
      ),
    };
  }

  /// The 68 px card the done state draws in place of the switch card: the zip
  /// that just landed and the tables inside it.
  Widget _copyCard(BuildContext context) {
    final colors = context.td;
    final bytes = controller.lastCopyBytes;
    final count = controller.tableCount;
    return TdCard(
      height: 68,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp18,
      ),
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
              TdIcons.fileArchive,
              size: TdSize.sp20,
              color: colors.acx,
            ),
          ),
          const SizedBox(width: TdSize.sp12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  controller.lastCopyFileName ?? BackupCopy.dash,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBodyLg,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 19 / TdSize.fsBodyLg,
                  ),
                ),
                Text(
                  '${BackupCopy.tables(count)}'
                  '${BackupCopy.separator}${BackupCopy.sizeExact(bytes)}',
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
        ],
      ),
    );
  }

  Widget _dots(BackupPageState state) {
    final running = state == BackupPageState.running;
    final restored = state == BackupPageState.restored;
    final caption = running
        ? BackupCopy.packing
        : (restored ? BackupCopy.filledIn : BackupCopy.last30Days);
    final trailing = switch (state) {
      BackupPageState.failed => BackupCopy.missedDays(controller.missedCount),
      BackupPageState.firstUse => BackupCopy.noneYet,
      BackupPageState.running => BackupCopy.packedCounter(
        controller.packedTables,
        controller.tableCount,
      ),
      BackupPageState.restored => null,
      _ => BackupCopy.keeps(controller.keepCopies),
    };
    final tables = controller.tables.take(3).join(BackupCopy.separator);
    return BackupDotsCard(
      days: _days(),
      caption: caption,
      trailing: trailing,
      showKey: !running && !restored,
      footnote: running && tables.isNotEmpty ? tables : null,
    );
  }

  /// The last 30 IST days, oldest first: a saved or missed copy, the running
  /// job's pending day, and today's ring.
  List<BackupDot> _days() {
    final runs = {
      for (final run in controller.currentJob?.runs30 ?? const <ExportRun>[])
        run.dayKey: run,
    };
    final today = dayKeyFor(istToday(now: controller.now));
    final running = controller.isRunning;
    final days = <BackupDot>[];
    for (var offset = BackupSchedule.historyDays - 1; offset >= 0; offset--) {
      final key = shiftDayKey(today, -offset);
      final run = runs[key];
      days.add(
        run == null
            ? BackupDot.none
            : (run.ok ? BackupDot.saved : BackupDot.missed),
      );
    }
    if (running) {
      days[days.length - 1] = BackupDot.pending;
    } else if (days.last == BackupDot.saved) {
      days[days.length - 1] = BackupDot.today;
    }
    return days;
  }

  Widget _restored(BuildContext context) {
    final colors = context.td;
    final result = controller.importResult.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        const TdBackBar(title: BackupCopy.restoreTitle),
        BackupHero(
          word: BackupCopy.done,
          chip: BackupCopy.restoredChip,
          chipAccent: true,
          sub: BackupCopy.fromDay(controller.restoredFrom.value?.dayKey),
        ),
        Row(
          spacing: TdSize.sp8,
          children: [
            _Signal(
              label: BackupCopy.records,
              value: BackupCopy.count(result?.records ?? 0),
            ),
            _Signal(
              label: BackupCopy.settings,
              value: BackupCopy.count(result?.settings ?? 0),
            ),
            _Signal(
              label: BackupCopy.skipped,
              value: BackupCopy.count(result?.skipped ?? 0),
            ),
          ],
        ),
        _dots(BackupPageState.restored),
        const Spacer(),
        TdToast(
          icon: TdIcons.check,
          label: BackupCopy.toastRestored,
          iconColor: colors.acx,
        ),
        const SizedBox(height: 50),
        TdButton(
          label: BackupCopy.doneButton,
          icon: TdIcons.check,
          onPressed: controller.dismissRestored,
        ),
      ],
    );
  }

  Widget _actions(BackupPageState state) {
    return switch (state) {
      BackupPageState.running => TdButton(
        label: BackupCopy.cancel,
        icon: TdIcons.x,
        kind: ButtonKind.secondary,
        onPressed: controller.cancel,
      ),
      BackupPageState.ready => TdButton(
        label: BackupCopy.saveCopy,
        icon: TdIcons.copy,
        onPressed: controller.saveCopy,
      ),
      BackupPageState.done => TdButton(
        label: BackupCopy.doneButton,
        icon: TdIcons.check,
        onPressed: controller.dismissDone,
      ),
      BackupPageState.failed => _primaryAndRestore(
        label: BackupCopy.pickAFolderButton,
        icon: TdIcons.folder,
        onPressed: controller.openFolderPicker,
      ),
      BackupPageState.firstUse => _primaryAndRestore(
        label: BackupCopy.turnOn,
        icon: TdIcons.power,
        onPressed: () => controller.setDaily(true),
        disabled: controller.settingDaily.value,
      ),
      BackupPageState.offline => _primaryAndRestore(
        label: BackupCopy.backUpNow,
        icon: TdIcons.refreshCw,
        onPressed: controller.startBackup,
        disabled: true,
      ),
      _ => _primaryAndRestore(
        label: BackupCopy.backUpNow,
        icon: TdIcons.refreshCw,
        onPressed: controller.startBackup,
        disabled: controller.starting.value,
      ),
    };
  }

  Widget _primaryAndRestore({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
    bool disabled = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TdButton(
          label: label,
          icon: icon,
          disabled: disabled,
          onPressed: onPressed,
        ),
        Row(
          spacing: TdSize.sp8,
          children: [
            Expanded(
              child: TdButton(
                label: BackupCopy.restore,
                icon: TdIcons.history,
                kind: ButtonKind.secondary,
                height: 46,
                onPressed: controller.openRestore,
              ),
            ),
            Expanded(
              child: TdButton(
                label: BackupCopy.saveCopy,
                icon: TdIcons.copy,
                kind: ButtonKind.secondary,
                height: 46,
                onPressed: controller.saveCopy,
                disabled: controller.savingCopy.value,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Signal extends StatelessWidget {
  const _Signal({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Expanded(
      child: Container(
        height: 57,
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp10,
          TdSize.sp9,
          TdSize.sp10,
          TdSize.sp8,
        ),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rTile),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp2,
          children: [
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwMedium,
                color: colors.mut,
                letterSpacing: TdSize.lsCaps,
                height: 14 / TdSize.fsCaption,
              ),
            ),
            Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsValue,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 24 / TdSize.fsValue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
