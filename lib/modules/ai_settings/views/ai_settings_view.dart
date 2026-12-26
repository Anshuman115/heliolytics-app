// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/ai_settings/controllers/ai_settings_controller.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_claude_card.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_form.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_set_up.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_parts.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_settings_copy.dart';
import 'package:heliolytics/modules/ai_settings/views/chatgpt_card.dart';

/// You > AI: the service that answers questions about the owner's data.
class AiSettingsView extends StatefulWidget {
  const AiSettingsView({super.key});

  @override
  State<AiSettingsView> createState() => _AiSettingsViewState();
}

class _AiSettingsViewState extends State<AiSettingsView> {
  final AiSettingsController controller = Get.find<AiSettingsController>();

  /// Hides a shown key before the phone draws the page among its open apps.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onInactive: controller.hideKey,
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  bool _welcoming = false;

  /// Tells the owner once that the ChatGPT plan is in use, also when the page
  /// was left or the app was stopped while the sign-in ended.
  void _welcomeOnce() {
    if (_welcoming || !controller.owesWelcome) return;
    _welcoming = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(controller.markWelcomed());
      unawaited(ChatGptCard.welcome(context));
    });
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    _welcomeOnce();
    return TdDiscardScope(
      dirty: controller.dirty,
      child: TdScreen(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            Builder(
              builder: (context) => TdBackBar(
                title: AiSettingsCopy.title,
                onBack: () => unawaited(TdDiscardScope.leave(context)),
              ),
            ),
            ..._content(),
          ],
        ),
      ),
    );
  });

  List<Widget> _content() {
    final state = controller.state;
    final failure = controller.loadFailure.value;
    return switch (state) {
      AiPageState.loading => const [
        TdLoading(
          child: Column(
            spacing: TdSize.sp10,
            children: [
              TdSkeleton(
                height: 60,
                radius: TdSize.rCard,
                tone: SkeletonTone.card,
              ),
              TdSkeleton(
                height: 110,
                radius: TdSize.rCard,
                tone: SkeletonTone.card,
              ),
              TdSkeleton(
                height: 170,
                radius: TdSize.rCard,
                tone: SkeletonTone.card,
              ),
            ],
          ),
        ),
      ],
      AiPageState.serverTooOld => const [
        AiText.hero(AiSettingsCopy.tooOldTitle),
        AiText.body(AiSettingsCopy.tooOldBody),
      ],
      AiPageState.loadFailed => [
        TdLoadFailed(
          caption: AiSettingsCopy.caption,
          title: AiSettingsCopy.notLoaded,
          message: AiSettingsCopy.failure(
            failure!,
            offline: controller.offline,
          ),
          tryAgainLabel: AiSettingsCopy.tryAgain,
          onTryAgain: () => unawaited(controller.load()),
        ),
      ],
      AiPageState.form || AiPageState.setUp => [
        if (failure != null)
          TdBanner(
            icon: TdIcons.cloudOff,
            title: AiSettingsCopy.offlineTitle,
            subtitle: AiSettingsCopy.offlineSub,
            actionLabel: AiSettingsCopy.retry,
            onAction: () => unawaited(controller.load()),
            size: TdBannerSize.offline,
          ),
        if (state == AiPageState.setUp)
          AiSetUp(controller: controller)
        else ...[
          AiForm(controller: controller),
          if (controller.settings?.keyReadable == false)
            AiRemoveButton(controller: controller),
        ],
        const AiClaudeCard(),
      ],
    };
  }
}
