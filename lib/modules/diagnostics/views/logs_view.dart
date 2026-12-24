// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/logging/log_record.dart';
import 'package:heliolytics/modules/diagnostics/controllers/logs_controller.dart';
import 'package:heliolytics/modules/diagnostics/views/logs_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

const double _logListMaxHeight = 323;

/// Strap › Logs (Y11): every retained day, newest first, with search, level
/// chips, expandable rows and export.
class LogsView extends GetView<LogsController> {
  const LogsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final colors = context.td;
      final expanded = controller.expanded.value;
      final rowCount = controller.rows.length;
      final exportFailed = controller.exportFailed.value;
      final clearFailure = controller.clearError.value;
      final exporting = controller.exporting.value;
      final clearing = controller.clearing.value;
      final query = controller.query.value;
      // An unread history is neither empty nor failed yet.
      final loading = controller.loading.value && state == LogsPageState.empty;
      return Scaffold(
        backgroundColor: colors.bg,
        body: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp16,
              TdSize.sp18,
              TdSize.sp16,
              TdSize.sp16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(
                  controller: controller,
                  state: state,
                  exportFailed: exportFailed,
                  clearFailure: clearFailure,
                  exporting: exporting,
                  clearing: clearing,
                  query: query,
                ),
                const SizedBox(height: TdSize.sp10),
                if (loading)
                  const TdSkeleton(
                    width: double.infinity,
                    height: _logListMaxHeight,
                    radius: TdSize.rLg,
                  )
                else if (state == LogsPageState.populated)
                  SizedBox(
                    height: _listHeight(controller.rows),
                    child: TdCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: TdSize.sp16,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          vertical: TdSize.sp4,
                        ),
                        itemCount: rowCount,
                        itemBuilder: (context, index) => _Row(
                          controller: controller,
                          row: controller.rows[index],
                          expanded: expanded,
                          colors: colors,
                        ),
                      ),
                    ),
                  )
                else if (state == LogsPageState.empty)
                  const _EmptyCard()
                else if (state == LogsPageState.filtered)
                  _NoResultsCard(controller: controller)
                else
                  _LoadFailedCard(controller: controller),
                const SizedBox(height: TdSize.sp10),
                if (!loading)
                  TdHandNote(
                    LogsCopy.note(state, multipleDays: controller.multipleDays),
                  ),
              ],
            ),
          ),
        ),
      );
    });
  }

  /// The design's card shows eight rows and then scrolls. The content height
  /// caps there so the hand note stays under the card with a long history.
  double _listHeight(List<LogsRow> rows) {
    var height = TdSize.sp4 * 2;
    var entries = 0;
    for (final row in rows) {
      if (row.isDay) {
        height += 18;
        continue;
      }
      final record = row.entry!;
      final text = record.text.isEmpty ? record.message : record.text;
      height += text.contains('\n') ? 48 : 33;
      entries++;
      if (entries == 8) break;
    }
    return height < _logListMaxHeight ? height : _logListMaxHeight;
  }
}

/// The fixed part of the page: back bar, hero, failure banner, chips, search.
class _Header extends StatelessWidget {
  const _Header({
    required this.controller,
    required this.state,
    required this.exportFailed,
    required this.clearFailure,
    required this.exporting,
    required this.clearing,
    required this.query,
  });

  final LogsController controller;
  final LogsPageState state;
  final bool exportFailed;
  final String? clearFailure;
  final bool exporting;
  final bool clearing;
  final String query;

  @override
  Widget build(BuildContext context) {
    final showActions =
        state == LogsPageState.populated || state == LogsPageState.filtered;
    final showSearch =
        state == LogsPageState.populated ||
        state == LogsPageState.filtered ||
        query.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TdBackBar(
          title: LogsCopy.title,
          actions: [
            if (showActions)
              TdPill(
                label: LogsCopy.exportAll,
                tone: PillTone.well,
                size: PillSize.compact,
                onTap: exporting || clearing ? null : () => controller.export(),
              ),
            Tooltip(
              message: LogsCopy.trashTooltip,
              excludeFromSemantics: true,
              child: TdIconButton(
                icon: TdIcons.trash2,
                label: LogsCopy.trashTooltip,
                onPressed: clearing || exporting
                    ? null
                    : () => controller.clear(),
              ),
            ),
          ],
        ),
        _Hero(controller: controller, state: state),
        if (exportFailed)
          TdBanner(
            icon: TdIcons.triangleAlert,
            title: LogsCopy.exportFailed,
            subtitle: LogsCopy.exportKept,
            actionLabel: LogsCopy.retry,
            onAction: exporting ? null : () => controller.export(),
          )
        else if (clearFailure != null)
          TdBanner(
            icon: TdIcons.triangleAlert,
            title: LogsCopy.clearFailedTitle,
            subtitle: LogsCopy.clearFailedSub,
            actionLabel: LogsCopy.retry,
            onAction: clearing ? null : () => controller.clear(),
          ),
        _Filters(controller: controller),
        if (showSearch) _SearchField(controller: controller),
      ],
    );
  }
}

/// The count hero: the visible entry count and its chip.
class _Hero extends StatelessWidget {
  const _Hero({required this.controller, required this.state});

  final LogsController controller;
  final LogsPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final empty = state == LogsPageState.empty;
    if (empty && controller.loading.value) {
      return const SizedBox(height: TdSize.fsNum62);
    }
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
            LogsCopy.heroSub(controller),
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
              selected: chip == current,
              size: PillSize.regular,
              labelColor: chip == current ? null : colors.ink,
              onTap: chip == current ? null : () => controller.setFilter(chip),
            ),
        ],
      ),
    );
  }
}

/// The pill search field over every retained day.
class _SearchField extends StatefulWidget {
  const _SearchField({required this.controller});

  final LogsController controller;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  late final TextEditingController _text;
  StreamSubscription<String>? _query;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.controller.query.value);
    _query = widget.controller.query.listen((value) {
      if (_text.text == value) return;
      _text.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    });
  }

  @override
  void dispose() {
    _query?.cancel();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Icon(TdIcons.search, size: 15, color: colors.dim),
          Expanded(
            child: TextField(
              controller: _text,
              onChanged: widget.controller.setQuery,
              maxLines: 1,
              textInputAction: TextInputAction.search,
              textAlignVertical: TextAlignVertical.center,
              autocorrect: false,
              enableSuggestions: false,
              cursorColor: colors.ink,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: colors.ink,
                height: 15 / TdSize.fsSm,
              ),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: LogsCopy.searchHint,
                hintStyle: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.dim,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One day header or one entry row inside the log card.
class _Row extends StatelessWidget {
  const _Row({
    required this.controller,
    required this.row,
    required this.expanded,
    required this.colors,
  });

  final LogsController controller;
  final LogsRow row;
  final LogRecord? expanded;
  final TdColors colors;

  @override
  Widget build(BuildContext context) {
    if (row.isDay) {
      return Container(
        decoration: row.dividerBefore
            ? BoxDecoration(
                border: Border(top: BorderSide(color: colors.line)),
              )
            : null,
        child: SizedBox(
          height: 18,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              LogsCopy.dayLabel(row.day!),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 18 / TdSize.fsLabel,
              ),
            ),
          ),
        ),
      );
    }

    final record = row.entry!;
    final open = identical(expanded, record);
    final key = logRecordKey(record);
    final (dotColor, labelColor) = _levelColors(record.level);
    return Container(
      decoration: row.dividerBefore
          ? BoxDecoration(
              border: Border(top: BorderSide(color: colors.line)),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TdTap(
            key: ValueKey('log-row-$key'),
            onTap: () => controller.toggleExpanded(record),
            child: Padding(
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
                      border: dotColor == null
                          ? Border.all(color: colors.df)
                          : null,
                    ),
                  ),
                  SizedBox(
                    width: TdSize.sp28,
                    child: Text(
                      LogsCopy.clockHm(record.at),
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: TdFont.fontMono,
                        fontSize: TdSize.fsTiny,
                        fontWeight: TdWeight.fwRegular,
                        color: colors.mut,
                        height: 13 / TdSize.fsTiny,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      record.text.isEmpty ? record.message : record.text,
                      maxLines: 2,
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
                    LogsCopy.levelLabel(record),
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
            ),
          ),
          if (open)
            Container(
              key: ValueKey('log-detail-$key'),
              margin: const EdgeInsets.only(bottom: TdSize.sp9),
              padding: const EdgeInsets.all(TdSize.sp10),
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: BorderRadius.circular(TdSize.r15),
              ),
              child: Text(
                record.message,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.ink,
                  height: 16 / TdSize.fsCaption,
                ),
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
    return TdCard(
      padding: const EdgeInsets.all(TdSize.sp18),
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

/// The card a search or chip with no matches leaves in place of the list.
class _NoResultsCard extends StatelessWidget {
  const _NoResultsCard({required this.controller});

  final LogsController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.all(TdSize.sp18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Text(
            LogsCopy.noResultsTitle,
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
            LogsCopy.noResultsHint,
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
            label: LogsCopy.clearFilters,
            icon: TdIcons.x,
            kind: ButtonKind.secondary,
            height: 40,
            radius: TdSize.rTile,
            onPressed: controller.clearFilters,
          ),
        ],
      ),
    );
  }
}

/// The card a failed store read leaves in place of the list.
class _LoadFailedCard extends StatelessWidget {
  const _LoadFailedCard({required this.controller});

  final LogsController controller;

  @override
  Widget build(BuildContext context) {
    return TdCard(
      padding: const EdgeInsets.all(TdSize.sp18),
      child: TdLoadFailed(
        caption: LogsCopy.loadFailedCaption,
        title: LogsCopy.loadFailedTitle,
        message: LogsCopy.loadFailedHint,
        tryAgainLabel: LogsCopy.retry,
        onTryAgain: controller.load,
      ),
    );
  }
}
