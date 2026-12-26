// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/error_messages.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/journal.dart';
import 'package:heliolytics/modules/journal/controllers/journal_controller.dart';
import 'package:heliolytics/modules/journal/views/journal_copy.dart';
import 'package:heliolytics/modules/journal/views/journal_parts.dart';
import 'package:heliolytics/modules/journal/views/journal_sheet.dart';

const EdgeInsets _cardPadding = EdgeInsets.all(TdSize.sp14);

/// Journal: what tends to follow each tag, then the notes, newest first.
class JournalView extends GetView<JournalController> {
  const JournalView({super.key});

  void _open(BuildContext context, String dayKey) => unawaited(
    openJournalSheet(
      context,
      dayKey: dayKey,
      known: controller.stored(dayKey),
      linksToPage: false,
    ),
  );

  @override
  Widget build(BuildContext context) => TdScreen(
    padding: const EdgeInsets.fromLTRB(
      TdSize.sp16,
      TdSize.sp10,
      TdSize.sp16,
      TdSize.sp16,
    ),
    top: Padding(
      padding: const EdgeInsets.only(top: TdSize.sp18),
      child: TdBackBar(
        title: JournalCopy.title,
        actions: [
          TdIconButton(
            icon: TdIcons.plus,
            label: JournalCopy.addNote,
            onPressed: () => _open(context, controller.todayKey),
          ),
        ],
      ),
    ),
    child: Obx(
      () => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          if (controller.offline)
            const TdBanner(
              icon: TdIcons.cloudOff,
              title: JournalCopy.offlineTitle,
              subtitle: JournalCopy.savedCopy,
              size: TdBannerSize.offline,
            ),
          ..._content(context),
        ],
      ),
    ),
  );

  List<Widget> _content(BuildContext context) {
    final notes = controller.notes;
    final status = controller.notesStatus.value;
    final effects = controller.effects.value;
    if (status == LoadStatus.failed && notes.isEmpty) {
      return [
        TdCard(
          padding: _cardPadding,
          child: TdLoadFailed(
            caption: JournalCopy.failedCaption,
            title: JournalCopy.notLoaded,
            message: friendlyError(controller.notesError.value!).message,
            tryAgainLabel: JournalCopy.tryAgain,
            onTryAgain: controller.load,
          ),
        ),
      ];
    }
    if (status == LoadStatus.loading && notes.isEmpty) return _loading();
    final hasEffects =
        effects != null &&
        (effects.effects.isNotEmpty || effects.waiting.isNotEmpty);
    if (notes.isEmpty && !hasEffects) return [_empty(context)];
    return [
      ..._follow(context, effects),
      const _Heading(JournalCopy.notesCaption),
      TdCard(
        padding: _cardPadding,
        child: notes.isEmpty
            ? Text(
                JournalCopy.noRecentNotes,
                style: journalSans(size: TdSize.fsBody, color: context.td.mut),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, note) in notes.indexed)
                    _NoteRow(
                      note: note,
                      unsaved: controller.isUnsaved(note.dayKey),
                      first: index == 0,
                      last: index == notes.length - 1,
                      onTap: () => _open(context, note.dayKey),
                    ),
                ],
              ),
      ),
    ];
  }

  Widget _empty(BuildContext context) => TdCard(
    padding: _cardPadding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp12,
      children: [
        Text(
          JournalCopy.empty,
          style: journalSans(
            size: TdSize.fsBodyLg,
            color: context.td.ink,
            height: 1.35,
          ),
        ),
        TdButton(
          label: JournalCopy.addNote,
          icon: TdIcons.plus,
          onPressed: () => _open(context, controller.todayKey),
        ),
      ],
    ),
  );

  List<Widget> _loading() => const [
    TdLoading(
      child: Column(
        spacing: TdSize.sp10,
        children: [
          TdSkeleton(
            height: 148,
            radius: TdSize.rCard,
            tone: SkeletonTone.card,
          ),
          TdSkeleton(
            height: 220,
            radius: TdSize.rCard,
            tone: SkeletonTone.card,
          ),
        ],
      ),
    ),
  ];

  List<Widget> _follow(BuildContext context, JournalEffects? effects) {
    if (effects == null) {
      return switch (controller.effectsStatus.value) {
        LoadStatus.failed => [
          const _Heading(JournalCopy.followCaption),
          TdCard(
            padding: _cardPadding,
            child: Row(
              spacing: TdSize.sp10,
              children: [
                Expanded(
                  child: Text(
                    JournalCopy.followFailed,
                    style: journalSans(
                      size: TdSize.fsBody,
                      color: context.td.ink,
                    ),
                  ),
                ),
                TdPill(
                  label: JournalCopy.tryAgain,
                  tone: PillTone.ink,
                  size: PillSize.compact,
                  onTap: () => unawaited(controller.loadEffects()),
                ),
              ],
            ),
          ),
        ],
        _ => const [
          TdLoading(
            child: TdSkeleton(
              height: 148,
              radius: TdSize.rCard,
              tone: SkeletonTone.card,
            ),
          ),
        ],
      };
    }
    return [
      if (effects.effects.isNotEmpty) ...[
        const _Heading(JournalCopy.followCaption, note: JournalCopy.followNote),
        for (final effect in effects.effects) _EffectCard(effect: effect),
      ],
      if (effects.waiting.isNotEmpty) ...[
        const _Heading(JournalCopy.waitingCaption),
        TdCard(
          padding: _cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp8,
            children: [
              for (final waiting in effects.waiting)
                _Pair(
                  label: JournalCopy.tag(waiting.tag),
                  value: JournalCopy.waiting(waiting),
                ),
            ],
          ),
        ),
      ],
    ];
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.caption, {this.note});

  final String caption;
  final String? note;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(TdSize.sp4, TdSize.sp6, TdSize.sp4, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp4,
      children: [
        JournalCaption(caption),
        if (note case final note?)
          Text(
            note,
            style: journalSans(
              size: TdSize.fsSm,
              color: context.td.mut,
              height: 1.35,
            ),
          ),
      ],
    ),
  );
}

/// A name with its value beside it, or under it when large text leaves no
/// room.
class _Pair extends StatelessWidget {
  const _Pair({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: TdSize.sp10,
      children: [
        Text(
          label,
          style: journalSans(
            size: TdSize.fsBodyLg,
            weight: TdWeight.fwBold,
            color: td.ink,
          ),
        ),
        Text(
          value,
          style: journalSans(size: TdSize.fsSm, color: td.mut),
        ),
      ],
    );
  }
}

class _EffectCard extends StatelessWidget {
  const _EffectCard({required this.effect});

  final JournalEffect effect;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: _cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          _Pair(
            label: JournalCopy.tag(effect.tag),
            value: JournalCopy.against(effect),
          ),
          for (final value in effect.metrics)
            if (value.metric != JournalMetric.unknown)
              Row(
                spacing: TdSize.sp8,
                children: [
                  TdDot(
                    size: 9,
                    kind: value.isEven
                        ? DotKind.fair
                        : (value.isBetter ? DotKind.good : DotKind.low),
                  ),
                  Expanded(
                    child: Text(
                      '${JournalCopy.metric(value.metric)} '
                      '${JournalCopy.change(value)}',
                      style: journalSans(size: TdSize.fsBody, color: td.ink),
                    ),
                  ),
                ],
              ),
        ],
      ),
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({
    required this.note,
    required this.unsaved,
    required this.first,
    required this.last,
    required this.onTap,
  });

  final JournalDay note;
  final bool unsaved;
  final bool first;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: TdTap.minReach),
        padding: EdgeInsets.only(
          top: first ? 0 : TdSize.sp10,
          bottom: last ? 0 : TdSize.sp10,
        ),
        decoration: BoxDecoration(
          border: first ? null : Border(top: BorderSide(color: td.line)),
        ),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp3,
                children: [
                  Wrap(
                    spacing: TdSize.sp8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        formatDayLabel(note.dayKey),
                        style: journalSans(
                          size: TdSize.fsCaption,
                          color: td.mut,
                        ),
                      ),
                      if (unsaved) const JournalNotSaved(),
                    ],
                  ),
                  if (note.isEmpty)
                    Text(
                      JournalCopy.removed,
                      style: journalSans(size: TdSize.fsBody, color: td.mut),
                    ),
                  if (note.tags.isNotEmpty)
                    Text(
                      JournalCopy.tags(note.tags),
                      style: journalSans(
                        size: TdSize.fsBody,
                        weight: TdWeight.fwSemibold,
                        color: td.ink,
                      ),
                    ),
                  if (note.text.isNotEmpty)
                    Text(
                      note.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: journalSans(
                        size: TdSize.fsBody,
                        color: td.ink,
                        height: 1.35,
                      ),
                    ),
                ],
              ),
            ),
            Icon(TdIcons.chevronRight, size: 14, color: td.dim),
          ],
        ),
      ),
    );
  }
}
