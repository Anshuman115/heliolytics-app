// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gpt_markdown/gpt_markdown.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/ai_chat.dart';
import 'package:heliolytics/data/services/ai/chatgpt_sign_in_service.dart';
import 'package:heliolytics/modules/ask/views/ask_copy.dart';
import 'package:heliolytics/modules/ask/views/ask_sources.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// An answer that ended: its text, the data it read, and why it ended early.
class AskAnswer extends StatelessWidget {
  const AskAnswer({
    super.key,
    required this.answer,
    required this.onCopy,
    required this.onPlan,
    this.onRetry,
  });

  final AiMessage answer;
  final VoidCallback onCopy;

  /// Answers come from the owner's ChatGPT plan.
  final bool onPlan;

  /// Set only for the last message; the server writes no other one again.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (answer.text.isNotEmpty)
          Semantics(
            onLongPressHint: AskCopy.copyAnswer,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: () {
                Feedback.forLongPress(context);
                onCopy();
              },
              child: AskAnswerText(answer.text),
            ),
          ),
        if (answer.sources.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: TdSize.sp6),
            child: _Sources(answer.sources),
          ),
        if (_ending case final ending?)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: TdSize.sp6),
            child: ending,
          ),
      ],
    );
  }

  Widget? get _ending {
    final failed = answer.status == AiMessageStatus.failed;
    if (!failed && answer.status != AiMessageStatus.stopped) return null;
    if (failed && onPlan && answer.error == 'ai_rate_limited') {
      return AskNotice(
        text: AskCopy.planLimit,
        action: AskCopy.manageUsage,
        onAction: openChatGptUsage,
        onRetry: onRetry,
      );
    }
    final setUp = failed && AskCopy.settingsCodes.contains(answer.error);
    return AskNotice(
      text: failed ? AskCopy.answerFailed(answer.error) : AskCopy.stopped,
      action: setUp ? AskCopy.openSettings : AskCopy.retry,
      onAction: setUp ? () => Get.toNamed<void>(Routes.aiSettings) : onRetry,
    );
  }
}

/// The text of an answer on the page, with its light formatting. The text is
/// from outside, so a link in it is plain text and a picture is left out:
/// nothing in an answer opens or loads.
class AskAnswerText extends StatelessWidget {
  const AskAnswerText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final body = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsBodyLg,
      fontWeight: TdWeight.fwRegular,
      height: 22 / TdSize.fsBodyLg,
      color: colors.ink,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp4),
      child: GptMarkdown(
        text,
        style: body,
        autolink: false,
        inlineLinkBuilder: (link) => TextSpan(text: link.label),
        imageBuilder: (_, _, _, _) => const SizedBox.shrink(),
        styleSheet: GptMarkdownStyleSheet(
          blockSpacing: TdSize.sp10,
          heading: HeadingStyle(
            textStyle: body.copyWith(
              fontSize: TdSize.fsTitle,
              fontWeight: TdWeight.fwBold,
            ),
            showDivider: false,
          ),
          list: ListStyle(bulletColor: colors.mut),
          inlineCode: InlineCodeStyle(
            fontFamily: TdFont.fontSans,
            color: colors.ink,
            backgroundColor: colors.well,
            borderWidth: 0,
          ),
          codeBlock: CodeBlockStyle(
            backgroundColor: colors.card,
            textColor: colors.ink,
            showLanguageLabel: false,
            showCopyButton: false,
          ),
          table: TableStyle(
            borderColor: colors.dl,
            headerBackground: colors.card,
            overflow: TableOverflow.scroll,
          ),
          blockQuote: BlockQuoteStyle(barColor: colors.dl),
          hr: HrStyle(color: colors.dl),
        ),
      ),
    );
  }
}

/// A sentence that says why there is no more, and the way on.
class AskNotice extends StatelessWidget {
  const AskNotice({
    super.key,
    required this.text,
    this.action,
    this.onAction,
    this.onRetry,
  });

  final String text;
  final String? action;
  final VoidCallback? onAction;

  /// Set when trying again is a second way on, beside [action].
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [
        Text(
          text,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            height: 17 / TdSize.fsLabel,
            color: colors.mut,
          ),
        ),
        if (action case final label? when onAction != null)
          Wrap(
            spacing: TdSize.sp8,
            runSpacing: TdSize.sp8,
            children: [
              TdPill(label: label, tone: PillTone.ink, onTap: onAction),
              if (onRetry != null)
                TdPill(
                  label: AskCopy.retry,
                  tone: PillTone.well,
                  onTap: onRetry,
                ),
            ],
          ),
      ],
    );
  }
}

/// What the answer read. Several sources fold into one line, so they do not
/// take more room than the answer.
class _Sources extends StatefulWidget {
  const _Sources(this.sources);

  final List<AiSource> sources;

  @override
  State<_Sources> createState() => _SourcesState();
}

class _SourcesState extends State<_Sources> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final sources = widget.sources;
    final chips = Wrap(
      spacing: TdSize.sp6,
      runSpacing: TdSize.sp6,
      children: [for (final source in sources) _SourceChip(source)],
    );
    if (sources.length == 1) return chips;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [
        Semantics(
          expanded: _open,
          child: TdTap(
            onTap: () => setState(() => _open = !_open),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp4,
              children: [
                Flexible(
                  child: Text(
                    AskCopy.basedOn(sources.length),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsLabel,
                      height: 17 / TdSize.fsLabel,
                      color: colors.mut,
                    ),
                  ),
                ),
                Icon(
                  _open ? TdIcons.chevronUp : TdIcons.chevronDown,
                  size: 14,
                  color: colors.mut,
                ),
              ],
            ),
          ),
        ),
        if (_open) chips,
      ],
    );
  }
}

/// One thing the answer read. A tap opens its page when the app has one.
class _SourceChip extends StatelessWidget {
  const _SourceChip(this.source);

  final AiSource source;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final open = sourceOpener(source);
    final large = tdLargeText(context);
    return TdTap(
      onTap: open,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp12,
          vertical: TdSize.sp7,
        ),
        decoration: BoxDecoration(
          color: open == null ? null : colors.card,
          border: open == null ? Border.all(color: colors.dl) : null,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp4,
          children: [
            Flexible(
              child: Text(
                source.label,
                maxLines: large ? null : 1,
                overflow: large ? null : TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwMedium,
                  height: 15 / TdSize.fsSm,
                  color: open == null ? colors.mut : colors.ink,
                ),
              ),
            ),
            if (open != null)
              Icon(TdIcons.chevronRight, size: 13, color: colors.mut),
          ],
        ),
      ),
    );
  }
}
