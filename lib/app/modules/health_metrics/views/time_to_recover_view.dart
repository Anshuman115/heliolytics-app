// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_back_bar.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/core/widgets/components/td_icon_button.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/core/widgets/td_screen.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/time_to_recover_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/app/modules/health_metrics/views/time_to_recover_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/time_to_recover_parts.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Health metrics › Time to recover: the window the longest workout sets, the
/// hours left and each recent workout's own window.
class TimeToRecoverView extends GetView<TimeToRecoverController> {
  const TimeToRecoverView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return TdScreen(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            const TdBackBar(
              title: TimeToRecoverCopy.title,
              padding: EdgeInsets.zero,
              actions: [TdIconButton(icon: TdIcons.info)],
            ),
            ..._content(context, state),
            const Spacer(),
          ],
        ),
      );
    });
  }

  List<Widget> _content(BuildContext context, TimeToRecoverPageState state) {
    return switch (state) {
      TimeToRecoverPageState.loading => const [TimeToRecoverSkeleton()],
      TimeToRecoverPageState.failed => [
        HealthMetricsBanner(
          failed: false,
          icon: TdIcons.triangleAlert,
          title: TimeToRecoverCopy.couldNotLoad,
          subtitle: TimeToRecoverCopy.title,
          onRetry: controller.retry,
        ),
        TimeToRecoverHero(controller: controller, state: state),
        const TimeToRecoverStatusCard(),
        _note(
          controller.phoneOffline
              ? TimeToRecoverCopy.checkConnection
              : HealthMetricsCopy.cloudIsQuiet,
        ),
      ],
      TimeToRecoverPageState.offline => [
        HealthMetricsBanner(
          failed: false,
          title: HealthMetricsCopy.offlineTitle,
          subtitle: switch (controller.savedCopyClock) {
            final clock? => TimeToRecoverCopy.savedCopyAt(clock),
            null => TimeToRecoverCopy.savedCopy,
          },
          onRetry: controller.retry,
        ),
        Opacity(
          opacity: HealthMetricsCopy.cachedFade,
          child: TimeToRecoverHero(controller: controller, state: state),
        ),
        Opacity(
          opacity: HealthMetricsCopy.cachedFade,
          child: TimeToRecoverWindowCard(controller: controller, state: state),
        ),
        Opacity(
          opacity: HealthMetricsCopy.cachedFade,
          child: TimeToRecoverListCard(
            controller: controller,
            showSource: false,
          ),
        ),
      ],
      TimeToRecoverPageState.hoursLeft => [
        TimeToRecoverHero(controller: controller, state: state),
        TimeToRecoverWindowCard(controller: controller, state: state),
        TimeToRecoverListCard(controller: controller, showSource: false),
      ],
      TimeToRecoverPageState.recovered => [
        TimeToRecoverHero(controller: controller, state: state),
        TimeToRecoverWindowCard(controller: controller, state: state),
        TimeToRecoverListCard(controller: controller, showSource: true),
      ],
      TimeToRecoverPageState.perWorkout => [
        TimeToRecoverHero(controller: controller, state: state),
        TimeToRecoverWorkoutsCard(controller: controller),
      ],
      TimeToRecoverPageState.noWorkout => [
        TimeToRecoverHero(controller: controller, state: state),
        TimeToRecoverWindowCard(controller: controller, state: state),
        StartWorkoutButton(
          onTap: () => Get.toNamed<void>(Routes.workoutSportChooser),
        ),
      ],
    };
  }

  /// The hand note under the row, right aligned as OpenPencil draws it.
  Widget _note(String text) =>
      Align(alignment: Alignment.centerRight, child: TdHandNote(text));
}
