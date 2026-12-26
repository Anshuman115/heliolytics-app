// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/core/widgets/components/td_modal_layer.dart';
import 'package:heliolytics/core/widgets/components/td_sheet_scope.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/modules/stress/controllers/stress_controller.dart';
import 'package:heliolytics/modules/stress/views/stress_copy.dart';
import 'package:heliolytics/modules/stress/views/stress_day_chart.dart';
import 'package:heliolytics/modules/stress/views/stress_error.dart';
import 'package:heliolytics/modules/stress/views/stress_header.dart';
import 'package:heliolytics/modules/stress/views/stress_hero.dart';
import 'package:heliolytics/modules/stress/views/stress_info_sheet.dart';
import 'package:heliolytics/modules/stress/views/stress_loading.dart';
import 'package:heliolytics/modules/stress/views/stress_no_data.dart';
import 'package:heliolytics/modules/stress/views/stress_zone_card.dart';

/// Day details › Stress: the latest reading, the half-hour day chart and the
/// two zone splits.
class StressView extends GetView<StressController> {
  const StressView({super.key, String? tag}) : viewTag = tag;

  final String? viewTag;

  @override
  String? get tag => viewTag;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final page = Stack(
        children: [
          TdScreen(child: _page(state)),
          TdModalLayer(
            label: StressCopy.infoTitle,
            onDismiss: controller.closeInfo,
            child: controller.infoOpen.value
                ? StressInfoSheet(onClose: controller.closeInfo)
                : null,
          ),
        ],
      );
      // Back closes the info sheet before it leaves the page.
      return TdSheetScope(
        open: controller.infoOpen.value,
        onClose: controller.closeInfo,
        child: page,
      );
    });
  }

  Widget _page(StressPageState state) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: TdSize.sp10,
    children: [
      StressHeader(controller: controller),
      if (state == StressPageState.loaded ||
          state == StressPageState.noSleepStress ||
          state == StressPageState.oneSample)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            StressHero(controller: controller),
            StressDayChart(controller: controller, state: state),
            _SleepCard(controller: controller, state: state),
            _WholeDayCard(controller: controller, state: state),
          ],
        )
      else
        Expanded(
          child: switch (state) {
            StressPageState.loading => const TdLoading(child: StressLoading()),
            StressPageState.error => Center(
              child: StressError(controller: controller),
            ),
            StressPageState.noData => Center(
              child: StressNoData(controller: controller),
            ),
            StressPageState.loaded ||
            StressPageState.noSleepStress ||
            StressPageState.oneSample => const SizedBox.shrink(),
          },
        ),
    ],
  );
}

class _SleepCard extends StatelessWidget {
  const _SleepCard({required this.controller, required this.state});

  final StressController controller;
  final StressPageState state;

  @override
  Widget build(BuildContext context) {
    final loaded = state == StressPageState.loaded;
    final split = controller.duringSleep;
    return StressZoneCard(
      title: StressCopy.duringSleep,
      icon: TdIcons.moon,
      actionLabel: loaded ? StressCopy.seeTrends : null,
      actionIcon: loaded ? TdIcons.arrowRight : null,
      onAction: loaded ? controller.openTrends : null,
      weights: [for (final zone in StressZone.values) split.percentIn(zone)],
      legendValues: [
        for (final zone in StressZone.values)
          StressCopy.percentValue(split.percentIn(zone)),
      ],
      caption: loaded ? StressCopy.sleepCaption : null,
      emptyMessage: loaded ? null : StressCopy.noSleepReadings,
    );
  }
}

class _WholeDayCard extends StatelessWidget {
  const _WholeDayCard({required this.controller, required this.state});

  final StressController controller;
  final StressPageState state;

  @override
  Widget build(BuildContext context) {
    final whole = controller.wholeDay;
    final oneSample = state == StressPageState.oneSample;
    return StressZoneCard(
      title: StressCopy.wholeDay,
      headerValue: oneSample
          ? StressCopy.oneReading
          : StressCopy.hours(controller.wholeDayHours),
      weights: [for (final zone in StressZone.values) whole.minutesIn(zone)],
      legendValues: [
        for (final zone in StressZone.values)
          oneSample
              ? _count(whole.minutesIn(zone))
              : StressCopy.minutes(whole.minutesIn(zone)),
      ],
      caption: StressCopy.wholeDayCaption,
    );
  }

  static String _count(int value) =>
      value == 0 ? StressCopy.empty : value.toString();
}
