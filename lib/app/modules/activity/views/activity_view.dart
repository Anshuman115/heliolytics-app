// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/activity/controllers/activity_controller.dart';
import 'package:heliolytics/app/modules/activity/views/activity_bar.dart';
import 'package:heliolytics/app/modules/activity/views/activity_detail_content.dart';
import 'package:heliolytics/app/modules/activity/views/activity_error_content.dart';
import 'package:heliolytics/app/modules/activity/views/activity_loading_content.dart';
import 'package:heliolytics/app/modules/activity/views/activity_unavailable_content.dart';
import 'package:heliolytics/app/modules/activity/views/activity_workout_content.dart';

/// Day details › Activity: one workout's heart rate, zone split and key
/// stats, or the reason the page cannot show them.
class ActivityView extends GetView<ActivityController> {
  const ActivityView({super.key});

  @override
  Widget build(BuildContext context) =>
      ActivityPageBody(controller: controller);
}

/// The page itself, over a controller the caller owns. The route uses
/// [ActivityView]; the shell's Activity tab owns the controller of today.
class ActivityPageBody extends StatelessWidget {
  const ActivityPageBody({super.key, required this.controller});

  final ActivityController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return ClipRRect(
      borderRadius: BorderRadius.circular(TdSize.rScreen),
      child: ColoredBox(
        color: colors.bg,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp16,
            TdSize.sp18,
            TdSize.sp16,
            TdSize.sp16,
          ),
          child: Obx(() {
            final state = controller.state;
            return Column(
              spacing: TdSize.sp10,
              children: [
                ActivityBar(
                  onBack: controller.close,
                  showEdit: switch (state) {
                    ActivityState.noHr ||
                    ActivityState.noZones ||
                    ActivityState.noKeyStats ||
                    ActivityState.loaded => true,
                    ActivityState.loading ||
                    ActivityState.error ||
                    ActivityState.unavailable ||
                    ActivityState.noDetail => false,
                  },
                ),
                Expanded(child: _content(state)),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _content(ActivityState state) {
    return switch (state) {
      ActivityState.loading => const ActivityLoadingContent(),
      ActivityState.error => ActivityErrorContent(controller: controller),
      ActivityState.unavailable => ActivityUnavailableContent(
        controller: controller,
      ),
      ActivityState.noDetail => ActivityDetailContent(controller: controller),
      ActivityState.noHr ||
      ActivityState.noZones ||
      ActivityState.noKeyStats ||
      ActivityState.loaded => ActivityWorkoutContent(
        controller: controller,
        state: state,
      ),
    };
  }
}
