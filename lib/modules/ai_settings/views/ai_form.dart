// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/ai/chatgpt_sign_in_service.dart';
import 'package:heliolytics/modules/ai_settings/controllers/ai_settings_controller.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_checks_card.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_model_sheet.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_parts.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_settings_copy.dart';
import 'package:heliolytics/modules/ai_settings/views/chatgpt_card.dart';
import 'package:heliolytics/modules/setup/views/setup_field.dart';

/// The form: a service, its address and key, a model, and where the data will
/// go. Nothing is saved before the test passed.
class AiForm extends StatelessWidget {
  const AiForm({super.key, required this.controller});

  final AiSettingsController controller;

  /// Loads the models once and opens them to pick from.
  Future<void> _pickModel(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!await controller.loadModels() || !context.mounted) return;
    final picked = await AiModelSheet.open(
      context,
      models: controller.models,
      current: controller.model.value,
    );
    if (picked != null) controller.setModel(picked);
  }

  void _save() {
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(controller.save());
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final onPlan = controller.picksChatGpt;
    final busy = controller.work.value != null;
    final checks = controller.checks.value;
    final failure = controller.failure.value;
    final saving = controller.work.value == AiWork.saving;
    final (title, body) = _intro();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        AiText.hero(title),
        AiText.body(body),
        AbsorbPointer(
          absorbing: busy,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              _services(),
              if (onPlan)
                ChatGptCard(controller: controller)
              else
                _connection(),
              if (!onPlan || controller.chatGptReady) _model(context, onPlan),
              if (controller.serviceId.value == 'custom') _advanced(context),
            ],
          ),
        ),
        AiCard(
          children: [
            Semantics(
              liveRegion: true,
              child: AiNote(
                icon: TdIcons.server,
                text: AiSettingsCopy.willGo(
                  controller.destination,
                  controller.host,
                ),
              ),
            ),
          ],
        ),
        if (checks != null)
          AiChecksCard(checks: checks, onPlan: onPlan, nothingSaved: true),
        if (failure != null)
          SetupFieldError(
            AiSettingsCopy.failure(
              failure,
              offline: controller.offline,
              onPlan: onPlan,
            ),
          ),
        if (onPlan && controller.limited)
          const TdButton(
            label: AiSettingsCopy.manageUsage,
            icon: TdIcons.externalLink,
            onPressed: openChatGptUsage,
          ),
        TdButton(
          label: saving ? AiSettingsCopy.testing : AiSettingsCopy.testAndSave,
          icon: saving ? TdIcons.loader : null,
          kind: onPlan && controller.limited
              ? ButtonKind.secondary
              : ButtonKind.primary,
          disabled: !controller.canSave && !saving,
          onPressed: saving ? null : _save,
        ),
        const AiText.body(AiSettingsCopy.testNote),
        // A running sign-in has its own Cancel.
        if (controller.changing.value && !controller.signingIn)
          TdButton(
            label: AiSettingsCopy.cancel,
            kind: ButtonKind.secondary,
            disabled: busy,
            onPressed: controller.cancelChange,
          ),
      ],
    );
  });

  (String, String) _intro() {
    final current = controller.settings;
    if (current?.service == null) {
      return (AiSettingsCopy.unsetTitle, AiSettingsCopy.unsetBody);
    }
    if (current!.keyReadable) {
      return (AiSettingsCopy.changeTitle, AiSettingsCopy.changeBody);
    }
    return current.usesChatGpt
        ? (
            AiSettingsCopy.unreadablePlanTitle,
            AiSettingsCopy.unreadablePlanBody,
          )
        : (AiSettingsCopy.unreadableTitle, AiSettingsCopy.unreadableBody);
  }

  Widget _services() => AiCard(
    children: [
      const AiLabel(AiSettingsCopy.service),
      Wrap(
        spacing: TdSize.sp8,
        runSpacing: TdSize.sp10,
        children: [
          for (final service in controller.services)
            TdPill(
              label: service.name,
              tone: service.id == controller.serviceId.value
                  ? PillTone.ink
                  : PillTone.well,
              size: PillSize.action,
              selected: service.id == controller.serviceId.value,
              onTap: () => controller.pickService(service.id),
            ),
        ],
      ),
    ],
  );

  Widget _connection() {
    final stored = controller.storedKeyHint;
    final hidden = controller.keyHidden.value;
    return AiCard(
      children: [
        AiField(
          label: AiSettingsCopy.address,
          value: controller.address.value,
          hint: AiSettingsCopy.addressHint,
          keyboardType: TextInputType.url,
          invalid: controller.addressInvalid,
          onChanged: controller.setAddress,
        ),
        if (controller.addressInvalid)
          const SetupFieldError(AiSettingsCopy.addressInvalid),
        AiField(
          label: AiSettingsCopy.key,
          value: controller.key.value,
          hint: stored != null
              ? AiSettingsCopy.storedKey(stored)
              : (controller.service.needsKey
                    ? AiSettingsCopy.keyHint
                    : AiSettingsCopy.keyOptionalHint),
          keyboardType: TextInputType.visiblePassword,
          obscured: hidden,
          onToggleObscured: controller.keyHidden.toggle,
          toggleLabel: hidden ? AiSettingsCopy.show : AiSettingsCopy.hide,
          onChanged: controller.setKey,
        ),
      ],
    );
  }

  Widget _model(BuildContext context, bool onPlan) {
    final loading = controller.work.value == AiWork.loadingModels;
    return AiCard(
      children: [
        if (onPlan) const ChatGptPlanRow(),
        AiField(
          label: AiSettingsCopy.model,
          value: controller.model.value,
          hint: AiSettingsCopy.modelHint,
          onChanged: controller.setModel,
        ),
        TdButton(
          label: loading
              ? AiSettingsCopy.loadingModels
              : AiSettingsCopy.loadModels,
          icon: loading ? TdIcons.loader : TdIcons.list,
          kind: ButtonKind.secondary,
          disabled: !controller.canConnect && !loading,
          onPressed: loading ? null : () => unawaited(_pickModel(context)),
        ),
        if (controller.noModels.value)
          const AiText.body(AiSettingsCopy.emptyModels),
      ],
    );
  }

  Widget _advanced(BuildContext context) {
    final open = controller.advancedOpen.value;
    final stored = controller.storedHeaders;
    return AiCard(
      children: [
        Semantics(
          expanded: open,
          child: TdTap(
            onTap: controller.advancedOpen.toggle,
            child: Row(
              children: [
                const Expanded(child: AiText.title(AiSettingsCopy.advanced)),
                Icon(
                  open ? TdIcons.chevronUp : TdIcons.chevronDown,
                  size: 18,
                  color: context.td.mut,
                ),
              ],
            ),
          ),
        ),
        if (open) ...[
          const AiText.body(AiSettingsCopy.headersBody),
          if (stored.isNotEmpty) ...[
            AiText.title(AiSettingsCopy.storedHeaders(stored)),
            TdButton(
              label: AiSettingsCopy.removeHeaders,
              kind: ButtonKind.secondary,
              onPressed: controller.clearStoredHeaders,
            ),
          ],
          for (final (index, header) in controller.headers.indexed) ...[
            AiField(
              label: AiSettingsCopy.headerName,
              value: header.name,
              hint: AiSettingsCopy.headerNameHint,
              onChanged: (name) => controller.setHeader(index, (
                name: name,
                value: controller.headers[index].value,
              )),
            ),
            AiField(
              label: AiSettingsCopy.headerValue,
              value: header.value,
              hint: AiSettingsCopy.headerValueHint,
              keyboardType: TextInputType.visiblePassword,
              obscured: controller.keyHidden.value,
              onToggleObscured: controller.keyHidden.toggle,
              toggleLabel: controller.keyHidden.value
                  ? AiSettingsCopy.show
                  : AiSettingsCopy.hide,
              onChanged: (value) => controller.setHeader(index, (
                name: controller.headers[index].name,
                value: value,
              )),
            ),
            TdButton(
              label: AiSettingsCopy.removeHeader,
              kind: ButtonKind.secondary,
              onPressed: () => controller.removeHeader(index),
            ),
          ],
          TdButton(
            label: AiSettingsCopy.addHeader,
            icon: TdIcons.plus,
            kind: ButtonKind.secondary,
            onPressed: controller.addHeader,
          ),
        ],
      ],
    );
  }
}
