// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/data_export/controllers/data_export_controller.dart';
import 'package:heliolytics/app/modules/data_export/views/data_export_copy.dart';
import 'package:heliolytics/app/modules/data_export/views/data_export_custom_sheet.dart';

/// You and settings › Data export: pick a range, pack the zip, then share
/// or save it.
class DataExportView extends StatefulWidget {
  const DataExportView({super.key});

  @override
  State<DataExportView> createState() => _DataExportViewState();
}

class _DataExportViewState extends State<DataExportView> {
  DataExportController get controller => Get.find<DataExportController>();

  Worker? _shareWorker;
  String? _shareError;

  @override
  void initState() {
    super.initState();
    _shareWorker = ever<Uint8List?>(controller.shareZip, _onShareZip);
  }

  @override
  void dispose() {
    _shareWorker?.dispose();
    super.dispose();
  }

  Future<void> _onShareZip(Uint8List? bytes) async {
    if (bytes == null || bytes.isEmpty) return;
    final name = DataExportCopy.fileName(
      controller.range.value,
      controller.rangeDays,
    );
    try {
      await Share.shareXFiles([
        XFile.fromData(bytes, name: name, mimeType: 'application/zip'),
      ]);
      if (!mounted) return;
      setState(() => _shareError = null);
    } catch (error) {
      AppLogger.instance.log(
        'Data export share failed',
        tag: 'data-export',
        error: error,
      );
      if (!mounted) return;
      setState(() => _shareError = DataExportCopy.shareFailed());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // Read every Rx the state and cards depend on so Obx rebuilds.
      final watchedJob = controller.job.value;
      if (watchedJob == null) {}
      final watchedRange = controller.range.value;
      if (watchedRange == ExportRange.days7) {}
      final watchedSheet = controller.customSheetOpen.value;
      final watchedStarting = controller.starting.value;
      final watchedSaved = controller.saved.value;
      final watchedFailure = controller.actionFailure.value;
      final watchedSaving = controller.saving.value;
      final watchedSharing = controller.sharing.value;
      final watchedOffline = controller.offline;
      assert(
        watchedSheet ||
            watchedStarting ||
            !watchedSaved ||
            watchedFailure != null ||
            !watchedSaving ||
            !watchedSharing ||
            !watchedOffline,
      );
      final state = controller.state;
      final sheetOpen = state == DataExportState.customRangeSheet;
      return Stack(
        children: [
          TdScreen(
            bottom: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                if (controller.saved.value)
                  const TdToast(
                    icon: TdIcons.check,
                    label: DataExportCopy.savedToast,
                  ),
                _actions(state),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                const _Header(),
                if (state == DataExportState.failed || _shareError != null)
                  TdBanner(
                    icon: TdIcons.triangleAlert,
                    title: DataExportCopy.bannerFailed,
                    subtitle: _shareError ?? DataExportCopy.bannerFailedSub,
                    actionLabel: DataExportCopy.retry,
                    onAction: controller.export,
                    size: TdBannerSize.problem,
                  ),
                if (state == DataExportState.offline)
                  TdBanner(
                    icon: TdIcons.cloudOff,
                    title: DataExportCopy.bannerOffline,
                    subtitle: DataExportCopy.offlineSub,
                    actionLabel: DataExportCopy.retry,
                    onAction: controller.export,
                    size: TdBannerSize.problem,
                  ),
                if (controller.actionFailure.value != null)
                  TdBanner(
                    icon: TdIcons.triangleAlert,
                    title: DataExportCopy.actionMessage(
                      controller.actionFailure.value!,
                    ),
                    subtitle: DataExportCopy.actionMessage(
                      controller.actionFailure.value!,
                    ),
                    size: TdBannerSize.problem,
                  ),
                _hero(state),
                if (state == DataExportState.readyToShare) ...[
                  _zipCard(),
                  _readyDotsCard(),
                ],
                if (state == DataExportState.exporting) _packingCard(),
                if (state != DataExportState.exporting &&
                    state != DataExportState.readyToShare) ...[
                  _rangeCard(),
                  _zipInfoCard(),
                ],
                const Spacer(),
              ],
            ),
          ),
          if (sheetOpen) DataExportCustomSheet(controller: controller),
        ],
      );
    });
  }

  Widget _hero(DataExportState state) => switch (state) {
    DataExportState.exporting => _Hero(
      word: DataExportCopy.packingNumber(controller.percent),
      chipLabel: DataExportCopy.packing,
      sub: DataExportCopy.exportingSub(
        controller.rangeDays,
        controller.tableCount,
      ),
      wordSize: TdSize.fsNum84,
    ),
    DataExportState.readyToShare => _Hero(
      word: DataExportCopy.ready,
      chipLabel: DataExportCopy.sizeExact(controller.sizeBytes),
      chipAccent: true,
      chipIcon: TdIcons.check,
      sub: DataExportCopy.heroSubForRange(controller.from, controller.to),
    ),
    DataExportState.failed => _Hero(
      word: DataExportCopy.heroNumber(controller.rangeDays),
      chipLabel: DataExportCopy.days,
      sub: DataExportCopy.failedNothing,
      wordSize: TdSize.fsHero,
    ),
    DataExportState.offline => _Hero(
      word: DataExportCopy.heroNumber(controller.rangeDays),
      chipLabel: DataExportCopy.days,
      sub: DataExportCopy.heroSubForRange(controller.from, controller.to),
      wordSize: TdSize.fsHero,
      dimWord: true,
    ),
    _ => _Hero(
      word: DataExportCopy.heroNumber(controller.rangeDays),
      chipLabel: DataExportCopy.days,
      sub: DataExportCopy.heroSubForRange(controller.from, controller.to),
      wordSize: TdSize.fsHero,
    ),
  };

  Widget _rangeCard() {
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(DataExportCopy.rangeCaption, style: _caption(context)),
              Text(
                DataExportCopy.rangeLabel(
                  controller.range.value,
                  controller.rangeDays,
                ),
                style: _caption(context),
              ),
            ],
          ),
          _DotsGrid(days: _daysFor(controller.rangeDays)),
          Row(
            spacing: TdSize.sp8,
            children: [
              _RangePill(
                label: DataExportCopy.days7,
                selected: controller.range.value == ExportRange.days7,
                onTap: () => controller.range.value = ExportRange.days7,
              ),
              _RangePill(
                label: DataExportCopy.days14,
                selected: controller.range.value == ExportRange.days14,
                onTap: () => controller.range.value = ExportRange.days14,
              ),
              _RangePill(
                label: DataExportCopy.days30,
                selected: controller.range.value == ExportRange.days30,
                onTap: () => controller.range.value = ExportRange.days30,
              ),
              _RangePill(
                label: DataExportCopy.days90,
                selected: controller.range.value == ExportRange.days90,
                onTap: () => controller.range.value = ExportRange.days90,
              ),
            ],
          ),
          Row(
            spacing: TdSize.sp8,
            children: [
              _RangePill(
                label: DataExportCopy.year1,
                selected: controller.range.value == ExportRange.year1,
                onTap: () => controller.range.value = ExportRange.year1,
              ),
              _RangePill(
                label: DataExportCopy.all,
                selected: controller.range.value == ExportRange.all,
                onTap: () => controller.range.value = ExportRange.all,
              ),
              _RangePill(
                label: DataExportCopy.custom,
                selected:
                    controller.range.value == ExportRange.custom ||
                    controller.customSheetOpen.value,
                onTap: controller.openCustomRange,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _packingCard() {
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(DataExportCopy.packingCaption, style: _caption(context)),
              Text(
                DataExportCopy.packedCounter(
                  controller.packedTables,
                  controller.tableCount,
                ),
                style: _caption(context),
              ),
            ],
          ),
          _DotsGrid(days: _daysFor(controller.rangeDays)),
        ],
      ),
    );
  }

  Widget _readyDotsCard() {
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(DataExportCopy.includedCaption, style: _caption(context)),
              Text(
                DataExportCopy.rangeLabel(
                  controller.range.value,
                  controller.rangeDays,
                ),
                style: _caption(context),
              ),
            ],
          ),
          _DotsGrid(days: _daysFor(controller.rangeDays)),
        ],
      ),
    );
  }

  Widget _zipCard() {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Row(
        spacing: TdSize.sp12,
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  DataExportCopy.fileName(
                    controller.range.value,
                    controller.rangeDays,
                  ),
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
                  DataExportCopy.zipLine(
                    controller.tableCount,
                    controller.sizeBytes,
                  ),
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

  Widget _zipInfoCard() {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Icon(TdIcons.fileSpreadsheet, size: TdSize.sp20, color: colors.acx),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  DataExportCopy.zipTitle,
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
                  DataExportCopy.tablesLine,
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
        ],
      ),
    );
  }

  Widget _actions(DataExportState state) => switch (state) {
    DataExportState.exporting => TdButton(
      label: DataExportCopy.cancel,
      icon: TdIcons.x,
      kind: ButtonKind.secondary,
      onPressed: controller.cancel,
    ),
    DataExportState.readyToShare => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TdButton(
          label: DataExportCopy.share,
          icon: TdIcons.share2,
          disabled: controller.sharing.value,
          onPressed: controller.share,
        ),
        TdButton(
          label: DataExportCopy.saveToFiles,
          icon: TdIcons.folderDown,
          kind: ButtonKind.secondary,
          disabled: controller.saving.value,
          onPressed: controller.save,
        ),
      ],
    ),
    DataExportState.failed => TdButton(
      label: DataExportCopy.tryAgain,
      icon: TdIcons.refreshCw,
      onPressed: controller.export,
    ),
    _ => TdButton(
      label: DataExportCopy.export,
      icon: TdIcons.download,
      disabled: controller.starting.value || state == DataExportState.offline,
      onPressed: controller.export,
    ),
  };

  TextStyle _caption(BuildContext context) => TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsCaption,
    fontWeight: TdWeight.fwMedium,
    color: context.td.mut,
    letterSpacing: TdSize.lsCaps,
    height: 14 / TdSize.fsCaption,
  );

  /// The last [count] IST days ending today, oldest first: good dots, the
  /// running job's pending today, otherwise today's ring.
  List<DotKind> _daysFor(int count) {
    final total = count <= 0 ? 30 : count;
    final capped = total > 30 ? 30 : total;
    final days = [for (var i = 0; i < capped; i++) DotKind.good];
    if (controller.isRunning) {
      days[days.length - 1] = DotKind.pending;
    } else {
      days[days.length - 1] = DotKind.today;
    }
    return days;
  }
}

class _Header extends StatelessWidget {
  const _Header();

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
              DataExportCopy.title,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 22 / TdSize.fsTitle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.word,
    required this.chipLabel,
    required this.sub,
    this.chipAccent = false,
    this.chipIcon,
    this.wordSize = TdSize.fsNum62,
    this.dimWord = false,
  });

  final String word;
  final String chipLabel;
  final String sub;
  final bool chipAccent;
  final IconData? chipIcon;

  /// The hero word's font size, which is also its line height.
  final double wordSize;

  /// Draws the word muted, as the offline frame does.
  final bool dimWord;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final line = wordSize;
    final wordColor = dimWord ? colors.dim : colors.ink;
    return Padding(
      padding: const EdgeInsets.only(
        top: TdSize.sp6,
        left: TdSize.sp4,
        right: TdSize.sp4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp5,
        children: [
          SizedBox(
            height: line,
            child: Row(
              spacing: TdSize.sp10,
              children: [
                Flexible(
                  child: Text(
                    word,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: line,
                      fontWeight: TdWeight.fwBold,
                      color: wordColor,
                      letterSpacing: -1.5,
                      height: 1,
                    ),
                  ),
                ),
                TdPill(
                  label: chipLabel,
                  icon: chipIcon,
                  tone: chipAccent ? PillTone.accent : PillTone.well,
                  size: PillSize.compact,
                ),
              ],
            ),
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }
}

class _DotsGrid extends StatelessWidget {
  const _DotsGrid({required this.days});

  final List<DotKind> days;

  @override
  Widget build(BuildContext context) {
    final visible = days.take(30).toList();
    return Wrap(
      spacing: TdSize.sp8,
      runSpacing: TdSize.sp8,
      children: [
        for (final day in visible) TdDot(kind: day, size: TdSize.sp20),
      ],
    );
  }
}

class _RangePill extends StatelessWidget {
  const _RangePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: TdPill(
        label: label,
        tone: selected ? PillTone.ink : PillTone.well,
        size: PillSize.compact,
        centered: true,
        onTap: onTap,
      ),
    );
  }
}
