// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/ai_chat.dart';
import 'package:heliolytics/modules/ask/controllers/ask_controller.dart';
import 'package:heliolytics/modules/ask/views/ask_answer.dart';
import 'package:heliolytics/modules/ask/views/ask_copy.dart';

/// The open chat. It follows the answer while the reader is at its end, and
/// stays put once they scroll up.
class AskThread extends StatefulWidget {
  const AskThread({super.key, required this.controller, required this.onCopy});

  final AskController controller;
  final ValueChanged<AiMessage> onCopy;

  @override
  State<AskThread> createState() => _AskThreadState();
}

class _AskThreadState extends State<AskThread> {
  /// How near the end still counts as being there.
  static const double _nearEnd = 40;

  final ScrollController _scroll = ScrollController();
  late final Worker _asked;
  bool _following = true;

  AskController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    // A new question or another chat brings the reader back to the end.
    _asked = everAll([controller.sending, controller.chatId], (_) {
      _following = true;
    });
  }

  @override
  void dispose() {
    _asked.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth == 0 && notification is ScrollUpdateNotification) {
      _following = notification.metrics.extentAfter <= _nearEnd;
    }
    return false;
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    if (notification.depth == 0 &&
        _following &&
        notification.metrics.extentAfter > 0) {
      _scroll.jumpTo(notification.metrics.maxScrollExtent);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _onMetrics,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: SingleChildScrollView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.only(top: TdSize.sp6, bottom: TdSize.sp12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Obx(_past), Obx(_running)],
          ),
        ),
      ),
    );
  }

  /// The questions and the ended answers. Apart from the running answer, so
  /// its new text does not draw them again.
  Widget _past() {
    if (controller.chatLoading.value) {
      return const TdLoading(child: _ThreadSkeleton());
    }
    if (controller.chatFailure.value case final failure?) {
      return _Notice(
        text: '${AskCopy.chatNotLoaded}. ${AskCopy.problem(failure)}',
        action: AskCopy.tryAgain,
        onAction: controller.retryFailed,
      );
    }
    final messages = controller.messages;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, message) in messages.indexed)
          if (message.isQuestion)
            _Question(message.text)
          else
            AskAnswer(
              key: ValueKey(message.id),
              answer: message,
              onCopy: () => widget.onCopy(message),
              onPlan: controller.usesChatGpt,
              onRetry: index == messages.length - 1
                  ? controller.retryAnswer
                  : null,
            ),
      ],
    );
  }

  Widget _running() {
    if (controller.sending.value case final question?) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_Question(question), const _Activity(AskCopy.sending)],
      );
    }
    final answer = controller.live.value;
    if (answer == null) return const SizedBox.shrink();
    final reading = controller.reading.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (answer.text.isNotEmpty) AskAnswerText(answer.text),
        if (controller.connectionLost.value)
          _Notice(
            text: AskCopy.connectionLost,
            action: AskCopy.checkAgain,
            onAction: controller.checkAgain,
          )
        else if (controller.stopping.value)
          const _Activity(AskCopy.stopping)
        else if (reading != null)
          _Activity(AskCopy.reading(reading))
        else if (answer.text.isEmpty)
          const _Activity(AskCopy.thinking),
      ],
    );
  }
}

class _Question extends StatelessWidget {
  const _Question(this.text);

  final String text;

  /// The share of the page a long question takes.
  static const double _share = 0.86;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp8, bottom: TdSize.sp12),
      child: Align(
        alignment: Alignment.centerRight,
        child: FractionallySizedBox(
          widthFactor: _share,
          child: Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: TdSize.sp14,
                vertical: TdSize.sp10,
              ),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(TdSize.rButton),
              ),
              child: Text(
                text,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwMedium,
                  height: 21 / TdSize.fsBodyLg,
                  color: colors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The quiet line that says what happens now.
class _Activity extends StatelessWidget {
  const _Activity(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp6),
        child: Row(
          spacing: TdSize.sp8,
          children: [
            TdSpinning(
              child: Icon(TdIcons.loader, size: 16, color: colors.mut),
            ),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  height: 17 / TdSize.fsLabel,
                  color: colors.mut,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One plain sentence and the way on.
class _Notice extends StatelessWidget {
  const _Notice({
    required this.text,
    required this.action,
    required this.onAction,
  });

  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: TdSize.sp6),
    child: AskNotice(text: text, action: action, onAction: onAction),
  );
}

class _ThreadSkeleton extends StatelessWidget {
  const _ThreadSkeleton();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: TdSize.sp8,
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: TdSkeleton(
          width: 220,
          height: 42,
          radius: TdSize.rButton,
          tone: SkeletonTone.card,
        ),
      ),
      SizedBox(height: TdSize.sp4),
      TdSkeleton(height: 14, tone: SkeletonTone.dl),
      TdSkeleton(height: 14, tone: SkeletonTone.dl),
      TdSkeleton(width: 180, height: 14, tone: SkeletonTone.dl),
    ],
  );
}
