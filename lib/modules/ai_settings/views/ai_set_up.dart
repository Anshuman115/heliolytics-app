// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/ai/chatgpt_sign_in_service.dart';
import 'package:heliolytics/modules/ai_settings/controllers/ai_settings_controller.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_checks_card.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_parts.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_settings_copy.dart';
import 'package:heliolytics/modules/ai_settings/views/chatgpt_card.dart';
import 'package:heliolytics/modules/setup/views/setup_field.dart';

/// The saved service: its switches, where the data goes, the test, and the
/// ways to change or remove it.
class AiSetUp extends StatelessWidget {
  const AiSetUp({super.key, required this.controller});

  final AiSettingsController controller;

  @override
  Widget build(BuildContext context) => Obx(() {
    final settings = controller.settings!;
    final onPlan = settings.usesChatGpt;
    final idle = controller.work.value == null;
    final testing = controller.work.value == AiWork.testing;
    final checks = controller.checks.value;
    final failure = controller.failure.value;
    final limited = onPlan && controller.limited;
    final canTest = !settings.needsAttention;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        if (settings.needsAttention) ChatGptCard(controller: controller),
        AiCard(
          spacing: TdSize.sp14,
          children: [
            AiSwitchRow(
              title: AiSettingsCopy.ai,
              subtitle: AiSettingsCopy.aiSub,
              value: settings.enabled,
              onChanged: idle
                  ? (value) => unawaited(controller.setEnabled(value))
                  : null,
            ),
            AiSwitchRow(
              title: AiSettingsCopy.briefs,
              subtitle: onPlan
                  ? AiSettingsCopy.briefsPlanSub
                  : AiSettingsCopy.briefsSub,
              value: settings.briefs,
              onChanged: idle && settings.enabled
                  ? (value) => unawaited(controller.setBriefs(value))
                  : null,
            ),
          ],
        ),
        AiCard(
          children: [
            _Fact(AiSettingsCopy.service, controller.savedServiceName),
            if (settings.model case final model?)
              _Fact(AiSettingsCopy.model, model),
            if (settings.host case final host?) ...[
              _Fact(AiSettingsCopy.host, host),
              AiNote(
                icon: TdIcons.server,
                text: AiSettingsCopy.goes(controller.savedDestination, host),
              ),
            ],
            if (onPlan) const ChatGptPlanRow(),
          ],
        ),
        if (checks != null) AiChecksCard(checks: checks, onPlan: onPlan),
        if (failure != null)
          SetupFieldError(
            AiSettingsCopy.failure(
              failure,
              offline: controller.offline,
              onPlan: onPlan,
            ),
          ),
        if (limited)
          const TdButton(
            label: AiSettingsCopy.manageUsage,
            icon: TdIcons.externalLink,
            onPressed: openChatGptUsage,
          ),
        TdButton(
          kind: limited ? ButtonKind.secondary : ButtonKind.primary,
          label: testing ? AiSettingsCopy.testing : AiSettingsCopy.testAgain,
          icon: testing ? TdIcons.loader : null,
          disabled: (!idle && !testing) || !canTest,
          onPressed: testing ? null : () => unawaited(controller.test()),
        ),
        TdButton(
          label: AiSettingsCopy.change,
          kind: ButtonKind.secondary,
          disabled: !idle,
          onPressed: controller.change,
        ),
        AiRemoveButton(controller: controller),
        if (onPlan && !settings.needsAttention)
          ChatGptCard(controller: controller),
      ],
    );
  });
}

/// Erases the saved service after asking.
class AiRemoveButton extends StatelessWidget {
  const AiRemoveButton({super.key, required this.controller});

  final AiSettingsController controller;

  Future<void> _ask(BuildContext context) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final remove = await AiDialog.open<bool>(
      context,
      AiDialog(
        title: AiSettingsCopy.removeTitle,
        body: controller.settings?.usesChatGpt ?? false
            ? AiSettingsCopy.removePlanBody
            : AiSettingsCopy.removeBody,
        actions: [
          Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(
                child: TdButton(
                  label: AiSettingsCopy.remove,
                  kind: ButtonKind.secondary,
                  height: 44,
                  radius: TdSize.rXl,
                  onPressed: () => navigator.pop(true),
                ),
              ),
              Expanded(
                child: TdButton(
                  label: AiSettingsCopy.keep,
                  height: 44,
                  radius: TdSize.rXl,
                  onPressed: () => navigator.pop(false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (remove ?? false) await controller.remove();
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final removing = controller.work.value == AiWork.removing;
    return TdButton(
      label: removing ? AiSettingsCopy.removing : AiSettingsCopy.remove,
      icon: removing ? TdIcons.loader : null,
      kind: ButtonKind.secondary,
      disabled: controller.work.value != null && !removing,
      onPressed: removing ? null : () => unawaited(_ask(context)),
    );
  });
}

/// One saved value under its name.
class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp2,
      children: [AiLabel(label), AiText.title(value)],
    ),
  );
}
