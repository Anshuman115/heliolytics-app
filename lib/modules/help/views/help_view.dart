// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/help/controllers/help_controller.dart';
import 'package:heliolytics/modules/help/views/help_copy.dart';

/// You and settings › Help: read the dots, the FAQ and the way to report a
/// problem.
class HelpView extends GetView<HelpController> {
  const HelpView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      // Android back steps through the frames.
      final leaves = state == HelpState.readTheDots;
      final page = TdScreen(
        bottom: state == HelpState.anAnswer
            ? const TdHandNote(HelpCopy.ringNote)
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            TdBackBar(
              title: state == HelpState.anAnswer
                  ? HelpCopy.faqTitle
                  : HelpCopy.title,
              onBack: leaves ? Get.back<void> : controller.back,
            ),
            Expanded(
              child: switch (state) {
                HelpState.readTheDots => _DotsGuide(controller: controller),
                HelpState.faqList => _FaqList(controller: controller),
                HelpState.anAnswer => _Answer(controller: controller),
              },
            ),
          ],
        ),
      );
      return TdSheetScope(open: !leaves, onClose: controller.back, child: page);
    });
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.word,
    this.sub,
    this.chipLabel,
    this.wordSize = TdSize.fsNum62,
  });

  final String word;
  final String? sub;
  final String? chipLabel;
  final double wordSize;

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
            height: wordSize,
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
                      fontSize: wordSize,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      letterSpacing: wordSize >= TdSize.fsNum38 ? -1.5 : null,
                      height: 1,
                    ),
                  ),
                ),
                if (chipLabel != null)
                  TdPill(
                    label: chipLabel!,
                    tone: PillTone.well,
                    size: PillSize.compact,
                  ),
              ],
            ),
          ),
          if (sub != null && sub!.isNotEmpty)
            Text(
              sub!,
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

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    return TdCard(
      padding:
          padding ??
          const EdgeInsets.symmetric(
            vertical: TdSize.sp18,
            horizontal: TdSize.sp20,
          ),
      child: child,
    );
  }
}

class _DotsGuide extends StatelessWidget {
  const _DotsGuide({required this.controller});

  final HelpController controller;

  static const List<DotKind> _sample = [
    DotKind.fair,
    DotKind.good,
    DotKind.fair,
    DotKind.good,
    DotKind.good,
    DotKind.fair,
    DotKind.fair,
    DotKind.good,
    DotKind.good,
    DotKind.good,
    DotKind.fair,
    DotKind.low,
    DotKind.fair,
    DotKind.good,
    DotKind.good,
    DotKind.good,
    DotKind.fair,
    DotKind.good,
    DotKind.good,
    DotKind.fair,
    DotKind.fair,
    DotKind.good,
    DotKind.good,
    DotKind.fair,
    DotKind.fair,
    DotKind.good,
    DotKind.fair,
    DotKind.good,
    DotKind.fair,
    DotKind.today,
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        const _Hero(
          word: HelpCopy.dotsTitle,
          sub: HelpCopy.dotsSub,
          wordSize: TdSize.fsDisplayXs,
        ),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              Wrap(
                spacing: TdSize.sp8,
                runSpacing: TdSize.sp8,
                children: [
                  for (final kind in _sample)
                    TdDot(kind: kind, size: TdSize.sp20),
                ],
              ),
              const Column(
                children: [
                  _Legend(
                    kind: DotKind.good,
                    label: HelpCopy.good,
                    sub: HelpCopy.goodSub,
                  ),
                  _Legend(
                    kind: DotKind.fair,
                    label: HelpCopy.fair,
                    sub: HelpCopy.fairSub,
                  ),
                  _Legend(
                    kind: DotKind.low,
                    label: HelpCopy.low,
                    sub: HelpCopy.lowSub,
                  ),
                  _Legend(
                    kind: DotKind.today,
                    label: HelpCopy.today,
                    sub: HelpCopy.todaySub,
                  ),
                  _Legend(
                    kind: DotKind.pending,
                    label: HelpCopy.pending,
                    sub: HelpCopy.pendingSub,
                  ),
                  _Legend(
                    kind: DotKind.empty,
                    label: HelpCopy.empty,
                    sub: HelpCopy.emptySub,
                  ),
                ],
              ),
            ],
          ),
        ),
        _Card(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp4,
            horizontal: TdSize.sp18,
          ),
          child: Column(
            children: [
              _EntryRow(
                icon: TdIcons.messagesSquare,
                label: HelpCopy.faqRow,
                onTap: controller.openFaq,
              ),
              _EntryRow(
                icon: TdIcons.externalLink,
                label: HelpCopy.issuesRow,
                onTap: controller.openIssues,
                divider: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.kind, required this.label, required this.sub});

  final DotKind kind;
  final String label;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp9,
        horizontal: TdSize.sp4,
      ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          SizedBox(
            width: TdSize.sp28,
            child: Align(
              alignment: Alignment.centerLeft,
              child: TdDot(kind: kind, size: TdSize.sp20),
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwRegular,
              color: colors.ink,
              height: 19 / TdSize.fsBodyLg,
            ),
          ),
          const Spacer(),
          Text(
            sub,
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

class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.divider = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        height: 44,
        decoration: divider
            ? BoxDecoration(
                border: Border(top: BorderSide(color: colors.line)),
              )
            : null,
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Icon(icon, size: TdSize.sp20, color: colors.acx),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.ink,
                  height: 19 / TdSize.fsBodyLg,
                ),
              ),
            ),
            Icon(TdIcons.chevronRight, size: TdSize.sp16, color: colors.dim),
          ],
        ),
      ),
    );
  }
}

class _FaqList extends StatelessWidget {
  const _FaqList({required this.controller});

  final HelpController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _Hero(word: HelpCopy.faqTitle, chipLabel: HelpCopy.answersChip),
        _Card(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp4,
            horizontal: TdSize.sp18,
          ),
          child: Column(
            children: [
              for (var i = 0; i < HelpCopy.questions.length; i++)
                _QuestionRow(
                  label: HelpCopy.questions[i],
                  divider: i > 0,
                  onTap: () => controller.openAnswer(i),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuestionRow extends StatelessWidget {
  const _QuestionRow({
    required this.label,
    required this.onTap,
    this.divider = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        height: 47,
        decoration: divider
            ? BoxDecoration(
                border: Border(top: BorderSide(color: colors.line)),
              )
            : null,
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.ink,
                  height: 19 / TdSize.fsBodyLg,
                ),
              ),
            ),
            Icon(TdIcons.chevronRight, size: TdSize.sp16, color: colors.dim),
          ],
        ),
      ),
    );
  }
}

class _Answer extends StatelessWidget {
  const _Answer({required this.controller});

  final HelpController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final index = controller.answerIndex;
    final answer = HelpCopy.answerFor(index);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: TdSize.sp4),
          child: Text(
            HelpCopy.questionAt(index),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsNum38,
              fontWeight: TdWeight.fwBold,
              color: colors.ink,
              height: 44 / TdSize.fsNum38,
            ),
          ),
        ),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp14,
            children: [
              Text(
                HelpCopy.answerCaption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              if (answer.isNotEmpty)
                Text(
                  answer,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsTitleSm,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.ink,
                    height: 22 / TdSize.fsTitleSm,
                  ),
                ),
              if (index == 0)
                const Row(
                  spacing: TdSize.sp12,
                  children: [
                    _SmallKey(kind: DotKind.good, label: HelpCopy.good),
                    _SmallKey(kind: DotKind.fair, label: HelpCopy.fair),
                    _SmallKey(kind: DotKind.low, label: HelpCopy.low),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SmallKey extends StatelessWidget {
  const _SmallKey({required this.kind, required this.label});

  final DotKind kind;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp5,
      children: [
        TdDot(kind: kind, size: TdSize.sp10),
        Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwRegular,
            color: colors.mut,
            height: 15 / TdSize.fsSm,
          ),
        ),
      ],
    );
  }
}
