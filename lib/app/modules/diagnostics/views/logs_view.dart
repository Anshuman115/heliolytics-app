// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/diagnostics/controllers/logs_controller.dart';
import 'package:heliolytics/app/modules/diagnostics/views/logs_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Strap › Logs (Y11): today's app log, newest first, with level chips.
class LogsView extends GetView<LogsController> {
  const LogsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final empty = controller.state == LogsPageState.empty;
      return TdScreen(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            _Header(controller: controller),
            _Hero(controller: controller, empty: empty),
            _Filters(controller: controller),
            if (controller.clearError.value != null)
              Text(
                LogsCopy.clearFailed,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwRegular,
                  color: context.td.acx,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            if (empty)
              const _EmptyCard()
            else ...[
              const _SearchField(),
              _LogList(controller: controller),
            ],
            TdHandNote(empty ? LogsCopy.emptyNote : LogsCopy.populatedNote),
          ],
        ),
      );
    });
  }
}

/// The back bar: back, the title, and the clear action.
class _Header extends StatelessWidget {
  const _Header({required this.controller});

  final LogsController controller;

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
              LogsCopy.title,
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
          Tooltip(
            message: LogsCopy.trashTooltip,
            child: TdIconButton(
              icon: TdIcons.trash2,
              onPressed: controller.clearing.value
                  ? null
                  : () => controller.clear(),
            ),
          ),
        ],
      ),
    );
  }
}

/// The count hero: the entry count and its chip, or `0 empty`.
class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.empty});

  final LogsController controller;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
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
            height: TdSize.fsNum62,
            child: Row(
              spacing: TdSize.sp10,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(
                    LogsCopy.heroCount(controller),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsNum62,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      letterSpacing: -1.5,
                      height: 1,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: TdSize.sp4),
                  child: empty
                      ? TdPill(
                          label: LogsCopy.emptyChip,
                          icon: TdIcons.inbox,
                          tone: PillTone.well,
                          size: PillSize.compact,
                          labelColor: colors.mut,
                        )
                      : const TdPill(
                          label: LogsCopy.entriesChip,
                          icon: TdIcons.list,
                          tone: PillTone.accent,
                          size: PillSize.compact,
                        ),
                ),
              ],
            ),
          ),
          Text(
            empty ? LogsCopy.nothingSub : LogsCopy.todaySub,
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

/// The level filter chips.
class _Filters extends StatelessWidget {
  const _Filters({required this.controller});

  final LogsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final current = controller.filter.value;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: TdSize.sp6,
        children: [
          for (final chip in LogsFilter.values)
            TdPill(
              label: LogsCopy.filterLabel(chip),
              tone: chip == current ? PillTone.accent : PillTone.well,
              size: PillSize.regular,
              labelColor: chip == current ? null : colors.ink,
              onTap: chip == current ? null : () => controller.setFilter(chip),
            ),
        ],
      ),
    );
  }
}

/// Pen's decorative search field: drawn, with no controller behind it.
class _SearchField extends StatelessWidget {
  const _SearchField();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rPill),
        border: Border.all(color: colors.line),
      ),
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.search, size: 15, color: colors.mut),
          Text(
            'Search logs',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwRegular,
              color: colors.dim,
              height: 15 / TdSize.fsSm,
            ),
          ),
          Text(
            '⌘K',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsTiny,
              fontWeight: TdWeight.fwRegular,
              color: colors.dim,
              height: 11 / TdSize.fsTiny,
            ),
          ),
        ],
      ),
    );
  }
}

/// The card holding the rows, with a hairline between them.
class _LogList extends StatelessWidget {
  const _LogList({required this.controller});

  final LogsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final entries = controller.entries;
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
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) Divider(height: 1, color: colors.line),
            _LogRow(entry: entries[i], colors: colors),
          ],
        ],
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.entry, required this.colors});

  final LogEntry entry;
  final TdColors colors;

  @override
  Widget build(BuildContext context) {
    final (dotColor, labelColor) = _levelColors(entry.level);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp9),
      child: Row(
        spacing: TdSize.sp8,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dotColor,
              border: dotColor == null ? Border.all(color: colors.df) : null,
            ),
          ),
          Text(
            LogsCopy.clockHm(entry.at),
            style: TextStyle(
              fontFamily: TdFont.fontMono,
              fontSize: TdSize.fsTiny,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 13 / TdSize.fsTiny,
            ),
          ),
          Expanded(
            child: Text(
              entry.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwMedium,
                color: colors.ink,
                height: 15 / TdSize.fsSm,
              ),
            ),
          ),
          Text(
            LogsCopy.levelLabel(entry),
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsTiny,
              fontWeight: TdWeight.fwBold,
              color: labelColor,
              height: 11 / TdSize.fsTiny,
            ),
          ),
        ],
      ),
    );
  }

  (Color?, Color) _levelColors(LogLevel? level) {
    return switch (level) {
      LogLevel.error || LogLevel.critical => (colors.ink, colors.ink),
      LogLevel.warning => (null, colors.dim),
      LogLevel.debug || LogLevel.verbose => (colors.df, colors.dim),
      _ => (colors.ac, colors.dim),
    };
  }
}

/// The empty card: title, hint and the way into Diagnostics.
class _EmptyCard extends StatelessWidget {
  const _EmptyCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.all(TdSize.sp18),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Text(
            LogsCopy.emptyTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsTitleSm,
              fontWeight: TdWeight.fwBold,
              color: colors.ink,
              height: 20 / TdSize.fsTitleSm,
            ),
          ),
          Text(
            LogsCopy.emptyHint,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          TdButton(
            label: LogsCopy.openDiagnostics,
            icon: TdIcons.flaskConical,
            kind: ButtonKind.secondary,
            height: 40,
            radius: TdSize.rTile,
            onPressed: () => Get.toNamed<void>(Routes.settingsDiagnostics),
          ),
        ],
      ),
    );
  }
}
