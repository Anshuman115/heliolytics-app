// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_sheet_scope.dart';
import 'package:heliolytics/core/widgets/components/td_back_bar.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/components/td_icon_button.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/modules/health_metrics/controllers/breathing_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/breathing_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/breathing_info_sheet.dart';
import 'package:heliolytics/modules/health_metrics/views/breathing_parts.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';

/// Health metrics › Breathing disturbances: last night's events per hour
/// against the personal band and the seven nights behind it.
class BreathingView extends GetView<BreathingController> {
  const BreathingView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      // The sheets sit outside TdScreen's Scaffold: the Material gives their text the theme's style instead of the debug underline.
      return TdSheetScope(
        open: controller.infoOpen.value,
        onClose: controller.closeInfo,
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              TdScreen(
                top: Padding(
                  padding: const EdgeInsets.only(top: TdSize.sp18),
                  child: TdBackBar(
                    title: BreathingCopy.title,
                    padding: EdgeInsets.zero,
                    actions: [
                      TdIconButton(
                        icon: TdIcons.info,
                        label: BreathingCopy.about,
                        onPressed: controller.openInfo,
                      ),
                    ],
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(
                  TdSize.sp16,
                  TdSize.sp10,
                  TdSize.sp16,
                  TdSize.sp16,
                ),
                child: _page(state),
              ),
              if (controller.infoOpen.value)
                BreathingInfoSheet(onClose: controller.closeInfo),
            ],
          ),
        ),
      );
    });
  }

  Widget _page(BreathingPageState state) => switch (state) {
    BreathingPageState.loading => const BreathingLoading(),
    BreathingPageState.failed => BreathingFailed(
      note: controller.phoneOffline
          ? BreathingCopy.checkConnection
          : HealthMetricsCopy.cloudIsQuiet,
      onRetry: controller.retry,
    ),
    BreathingPageState.offline => BreathingOffline(
      controller: controller,
      onRetry: controller.retry,
    ),
    BreathingPageState.noData => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        BreathingHeroCard(controller: controller, note: controller.note),
        BreathingBandCard(controller: controller),
        BreathingWeekCard(controller: controller),
      ],
    ),
    BreathingPageState.aboveBand ||
    BreathingPageState.inBand ||
    BreathingPageState.infoSheet => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        BreathingHeroCard(controller: controller, note: controller.note),
        BreathingBandCard(controller: controller),
        BreathingWeekCard(controller: controller),
      ],
    ),
  };
}

/// 04 loading: three skeleton cards.
class BreathingLoading extends StatelessWidget {
  const BreathingLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        BreathingCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              breathingBar(td.dl, 120, 16),
              breathingBar(td.dl, 128, 58),
              breathingBar(td.dl, 288, 10),
              breathingBar(td.dl, 200, 10),
            ],
          ),
        ),
        BreathingCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp14,
            children: [
              breathingBar(td.dl, 120, 10),
              Container(
                height: 8,
                decoration: BoxDecoration(
                  color: td.dl,
                  borderRadius: BorderRadius.circular(TdSize.rXs),
                ),
              ),
            ],
          ),
        ),
        BreathingCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp14,
            children: [
              breathingBar(td.dl, 100, 10),
              SizedBox(
                height: 12,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    return Stack(
                      children: [
                        for (var index = 0; index < 7; index++)
                          Positioned(
                            left: width * (index + 0.5) / 7 - 6,
                            child: const TdDot(kind: DotKind.empty, size: 12),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 05 failed: the prominent notice, the empty hero and the status card.
class BreathingFailed extends StatelessWidget {
  const BreathingFailed({super.key, required this.note, required this.onRetry});

  final String note;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        HealthMetricsBanner(
          failed: false,
          prominent: true,
          title: BreathingCopy.couldNotLoad,
          subtitle: BreathingCopy.title,
          icon: TdIcons.triangleAlert,
          actionLabel: BreathingCopy.retry,
          onRetry: onRetry,
        ),
        const BreathingCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp6,
            children: [
              BreathingCaptionRow(
                caption: BreathingCopy.lastNightCaption,
                value: BreathingCopy.dash,
              ),
              BreathingPendingNumber(),
            ],
          ),
        ),
        const BreathingStatusCard(),
        BreathingNoteRow(note),
      ],
    );
  }
}

/// 06 offline: the saved copy under its banner, drawn lighter.
class BreathingOffline extends StatelessWidget {
  const BreathingOffline({
    super.key,
    required this.controller,
    required this.onRetry,
  });

  final BreathingController controller;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        HealthMetricsBanner(
          failed: false,
          prominent: true,
          title: HealthMetricsCopy.offlineTitle,
          subtitle: BreathingCopy.savedCopyAt(
            controller.savedCopyClock ?? HealthMetricsCopy.dash,
          ),
          icon: TdIcons.wifiOff,
          actionLabel: BreathingCopy.retry,
          onRetry: onRetry,
        ),
        Opacity(
          opacity: HealthMetricsCopy.cachedFade,
          child: BreathingHeroCard(
            controller: controller,
            note: BreathingCopy.savedCopyNote,
          ),
        ),
        Opacity(
          opacity: HealthMetricsCopy.cachedFade,
          child: BreathingBandCard(controller: controller),
        ),
        Opacity(
          opacity: HealthMetricsCopy.cachedFade,
          child: BreathingWeekCard(controller: controller),
        ),
      ],
    );
  }
}
