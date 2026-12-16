// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/feedback.dart';
import 'package:heliolytics/app/modules/help/controllers/help_controller.dart';
import 'package:heliolytics/app/modules/help/views/help_copy.dart';

/// You and settings › Help: read the dots, the FAQ, and feedback with an
/// optional log.
class HelpView extends GetView<HelpController> {
  const HelpView({super.key});

  /// OpenPencil draws the sent toast 134 px above the screen's bottom edge, clear of
  /// the pinned Done button.
  static const double _sentToastBottom = 134;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = controller.kind.value;
      final _ = controller.text.value;
      final _ = controller.attachLog.value;
      final _ = controller.sending.value;
      final state = controller.state;
      return Stack(
        children: [
          TdScreen(
            bottom: _bottom(state),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                _Header(
                  title: _titleFor(state),
                  onBack: controller.state == HelpState.readTheDots
                      ? () => Get.back<void>()
                      : controller.back,
                ),
                Expanded(child: _body(state)),
              ],
            ),
          ),
          if (state == HelpState.feedbackSent)
            const Positioned(
              left: TdSize.sp16,
              right: TdSize.sp16,
              bottom: _sentToastBottom,
              child: TdToast(icon: TdIcons.check, label: HelpCopy.toastSent),
            ),
        ],
      );
    });
  }

  Widget? _bottom(HelpState state) => switch (state) {
    HelpState.anAnswer => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        const TdHandNote(HelpCopy.ringNote),
        TdButton(
          label: HelpCopy.feedbackRow,
          icon: TdIcons.sendHorizontal,
          kind: ButtonKind.secondary,
          onPressed: controller.openFeedbackForm,
        ),
      ],
    ),
    HelpState.feedbackSent => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        const TdHandNote(HelpCopy.sentNote),
        TdButton(
          label: HelpCopy.done,
          icon: TdIcons.check,
          onPressed: controller.dismissSent,
        ),
      ],
    ),
    HelpState.feedbackForm || HelpState.sending => TdButton(
      label: HelpCopy.send,
      icon: TdIcons.sendHorizontal,
      disabled: !controller.canSend || controller.sending.value,
      onPressed: controller.send,
    ),
    HelpState.sendFailed => TdButton(
      label: HelpCopy.tryAgain,
      icon: TdIcons.refreshCw,
      onPressed: controller.retry,
    ),
    HelpState.readTheDots || HelpState.faqList => null,
  };

  String _titleFor(HelpState state) => switch (state) {
    HelpState.readTheDots || HelpState.faqList => HelpCopy.title,
    HelpState.anAnswer => HelpCopy.faqTitle,
    _ => HelpCopy.feedbackTitle,
  };

  Widget _body(HelpState state) => switch (state) {
    HelpState.readTheDots => _DotsGuide(controller: controller),
    HelpState.faqList => _FaqList(controller: controller),
    HelpState.anAnswer => _Answer(controller: controller),
    HelpState.feedbackForm ||
    HelpState.sending => _FeedbackForm(controller: controller, failed: false),
    HelpState.sendFailed => _FeedbackForm(controller: controller, failed: true),
    HelpState.feedbackSent => _FeedbackSent(controller: controller),
  };
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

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
          TdIconButton(icon: TdIcons.chevronLeft, onPressed: onBack),
          Expanded(
            child: Text(
              title,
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
    this.sub,
    this.chipLabel,
    this.chipAccent = false,
    this.chipIcon,
    this.wordSize = TdSize.fsNum62,
  });

  final String word;
  final String? sub;
  final String? chipLabel;
  final bool chipAccent;
  final IconData? chipIcon;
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
                    icon: chipIcon,
                    tone: chipAccent ? PillTone.accent : PillTone.well,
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
    return Container(
      padding:
          padding ??
          const EdgeInsets.symmetric(
            vertical: TdSize.sp18,
            horizontal: TdSize.sp20,
          ),
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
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
                icon: TdIcons.sendHorizontal,
                label: HelpCopy.feedbackRow,
                onTap: controller.openFeedbackForm,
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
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
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        const _Hero(word: HelpCopy.faqTitle, chipLabel: HelpCopy.answersChip),
        Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: TdSize.sp16),
          decoration: BoxDecoration(
            color: colors.well,
            borderRadius: BorderRadius.circular(TdSize.rXl),
          ),
          child: Row(
            spacing: TdSize.sp10,
            children: [
              Icon(TdIcons.search, size: 18, color: colors.mut),
              Text(
                HelpCopy.searchHint,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.dim,
                  height: 19 / TdSize.fsBodyLg,
                ),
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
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

class _FeedbackForm extends StatefulWidget {
  const _FeedbackForm({required this.controller, required this.failed});

  final HelpController controller;
  final bool failed;

  @override
  State<_FeedbackForm> createState() => _FeedbackFormState();
}

class _FeedbackFormState extends State<_FeedbackForm> {
  late final TextEditingController _text = TextEditingController(
    text: widget.controller.text.value,
  );

  HelpController get controller => widget.controller;
  bool get failed => widget.failed;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        if (failed)
          TdBanner(
            icon: TdIcons.cloudOff,
            title: HelpCopy.failedWord,
            subtitle: HelpCopy.failedSub,
            actionLabel: HelpCopy.retry,
            onAction: controller.retry,
            size: TdBannerSize.problem,
          ),
        const _Hero(word: HelpCopy.formWord, sub: HelpCopy.formSub),
        Container(
          padding: const EdgeInsets.all(TdSize.sp4),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(TdSize.rTile),
          ),
          child: Row(
            spacing: TdSize.sp4,
            children: [
              for (final kind in FeedbackKind.values)
                Expanded(
                  child: _Segment(
                    label: HelpCopy.kindSegment(kind),
                    selected: controller.kind.value == kind,
                    onTap: () => controller.setKind(kind),
                  ),
                ),
            ],
          ),
        ),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              Container(
                height: 130,
                padding: const EdgeInsets.all(TdSize.sp14),
                decoration: BoxDecoration(
                  color: colors.well,
                  borderRadius: BorderRadius.circular(TdSize.rXl),
                ),
                child: TextField(
                  controller: _text,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsTitleSm,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.ink,
                    height: 22 / TdSize.fsTitleSm,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: controller.setText,
                ),
              ),
              Text(
                HelpCopy.counter(
                  controller.text.value.length,
                  HelpController.maxTextLength,
                ),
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
        ),
        _Card(
          padding: const EdgeInsets.all(TdSize.sp18),
          child: Row(
            spacing: TdSize.sp12,
            children: [
              Icon(TdIcons.scrollText, size: TdSize.sp20, color: colors.acx),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: TdSize.sp2,
                  children: [
                    Text(
                      HelpCopy.attachLog,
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
                      HelpCopy.attachLogSub,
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
                value: controller.attachLog.value,
                onChanged: controller.setAttachLog,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? colors.ink : colors.card,
          borderRadius: BorderRadius.circular(TdSize.rButton - 4),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            fontWeight: TdWeight.fwBold,
            color: selected ? colors.bg : colors.mut,
            height: 17 / TdSize.fsLabel,
          ),
        ),
      ),
    );
  }
}

class _FeedbackSent extends StatelessWidget {
  const _FeedbackSent({required this.controller});

  final HelpController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final kind = controller.kind.value ?? FeedbackKind.idea;
    final note = controller.text.value.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        const _Hero(
          word: HelpCopy.sentWord,
          sub: HelpCopy.sentSub,
          chipLabel: HelpCopy.sentChip,
          chipAccent: true,
          chipIcon: TdIcons.check,
        ),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp10,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    HelpCopy.yourNote,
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
                    HelpCopy.kindLabel(kind),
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
              if (note.isNotEmpty)
                Text(
                  note,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsTitleSm,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.ink,
                    height: 22 / TdSize.fsTitleSm,
                  ),
                ),
              if (controller.attachLog.value)
                const TdPill(
                  label: HelpCopy.logAttached,
                  icon: TdIcons.paperclip,
                  tone: PillTone.well,
                  size: PillSize.compact,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
