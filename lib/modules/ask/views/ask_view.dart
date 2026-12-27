// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/ai_chat.dart';
import 'package:heliolytics/modules/ask/controllers/ask_controller.dart';
import 'package:heliolytics/modules/ask/views/ask_answer.dart';
import 'package:heliolytics/modules/ask/views/ask_chats_sheet.dart';
import 'package:heliolytics/modules/ask/views/ask_composer.dart';
import 'package:heliolytics/modules/ask/views/ask_copy.dart';
import 'package:heliolytics/modules/ask/views/ask_gate_card.dart';
import 'package:heliolytics/modules/ask/views/ask_plan_line.dart';
import 'package:heliolytics/modules/ask/views/ask_thread.dart';
import 'package:heliolytics/modules/ask/views/ask_welcome.dart';
import 'package:heliolytics/modules/live_glance/views/live_glance_capsule.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';

/// The Ask tab: a chat about the owner's own data.
class AskView extends StatefulWidget {
  const AskView({super.key});

  @override
  State<AskView> createState() => _AskViewState();
}

class _AskViewState extends State<AskView> with WidgetsBindingObserver {
  static const Duration _toastTime = Duration(seconds: 2);

  final AskController controller = Get.find<AskController>();
  final FocusNode _question = FocusNode();
  Timer? _toast;
  bool _typing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _toast?.cancel();
    _question.dispose();
    super.dispose();
  }

  /// The nav leaves its room to the chat while the keyboard is open. A closed
  /// keyboard leaves the question, or it opens again on the way back from a
  /// page.
  @override
  void didChangeMetrics() {
    final typing = View.of(context).viewInsets.bottom > 0;
    if (typing == _typing) return;
    if (!typing) _question.unfocus();
    setState(() => _typing = typing);
  }

  void _copy(AiMessage answer) {
    unawaited(Clipboard.setData(ClipboardData(text: answer.text)));
    _toast?.cancel();
    setState(() {
      _toast = Timer(_toastTime, () => setState(() => _toast = null));
    });
  }

  void _openChats() {
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(showAskChats(context, controller));
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(TdSize.rScreen),
      child: ColoredBox(
        color: context.td.bg,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp16,
            TdSize.sp18,
            TdSize.sp16,
            TdSize.sp16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Obx(
                () => _TopBar(
                  onNewChat: controller.blank ? null : controller.newChat,
                  onChats: controller.gate == AskGate.serverTooOld
                      ? null
                      : _openChats,
                ),
              ),
              const SizedBox(height: TdSize.sp10),
              Obx(
                () => controller.offline
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: TdSize.sp8),
                        child: TdBanner(
                          size: TdBannerSize.offline,
                          icon: TdIcons.cloudOff,
                          title: AskCopy.offlineTitle,
                          subtitle: AskCopy.offlineSub,
                          actionLabel: AskCopy.retry,
                          onAction: controller.loadSettings,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(child: Obx(_body)),
                    if (_toast != null)
                      const Positioned(
                        left: 0,
                        right: 0,
                        bottom: TdSize.sp8,
                        child: Center(
                          child: TdToast(
                            icon: TdIcons.check,
                            label: AskCopy.copied,
                            size: TdToastSize.compact,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Obx(_bottom),
              if (!_typing) ...[
                const SizedBox(height: TdSize.sp8),
                TdTabBar(
                  nav: TdNav(
                    active: NavTab.ask,
                    onTap: (tab) => Get.find<ShellNavController>().open(tab),
                  ),
                  capsule: const LiveGlanceCapsule(gap: TdSize.sp8),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (!controller.blank) {
      return AskThread(controller: controller, onCopy: _copy);
    }
    return switch (controller.gate) {
      AskGate.loading => const TdLoading(child: AskWelcomeSkeleton()),
      AskGate.ready => switch (controller.starters.value) {
        null => const TdLoading(child: AskWelcomeSkeleton()),
        final starters => AskWelcome(
          starters: starters,
          onAsk: controller.askStarter,
        ),
      },
      _ => SingleChildScrollView(child: AskGateCard(controller: controller)),
    };
  }

  Widget _bottom() {
    if (controller.gate == AskGate.ready) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (controller.problem.value case final problem?)
            Padding(
              padding: const EdgeInsets.only(top: TdSize.sp8),
              child: AskNotice(text: AskCopy.problem(problem)),
            ),
          const SizedBox(height: TdSize.sp8),
          AskComposer(controller: controller, focus: _question),
          if (!_typing) ...[
            const SizedBox(height: TdSize.sp6),
            if (controller.usesChatGpt) const AskPlanLine(),
            const _Caution(),
          ],
        ],
      );
    }
    if (controller.blank || controller.gate == AskGate.loading) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp8),
      child: AskGateCard(controller: controller, compact: true),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onNewChat, required this.onChats});

  final VoidCallback? onNewChat;
  final VoidCallback? onChats;

  static const double _button = 32;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp6, TdSize.sp4, TdSize.sp6, 0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _button),
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Expanded(
              child: Text(
                AskCopy.title,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTitleSm,
                  fontWeight: TdWeight.fwBold,
                  color: context.td.ink,
                ),
              ),
            ),
            if (onNewChat != null)
              TdIconButton(
                icon: TdIcons.plus,
                label: AskCopy.newChat,
                size: _button,
                onPressed: onNewChat,
              ),
            if (onChats != null)
              TdIconButton(
                icon: TdIcons.history,
                label: AskCopy.pastChats,
                size: _button,
                onPressed: onChats,
              ),
          ],
        ),
      ),
    );
  }
}

class _Caution extends StatelessWidget {
  const _Caution();

  @override
  Widget build(BuildContext context) => Text(
    AskCopy.caution,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsCaption,
      fontWeight: TdWeight.fwRegular,
      height: 14 / TdSize.fsCaption,
      color: context.td.mut,
    ),
  );
}
