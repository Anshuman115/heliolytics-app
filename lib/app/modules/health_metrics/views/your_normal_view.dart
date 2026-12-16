// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/core/widgets/components/td_icon_button.dart';
import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/core/widgets/td_screen.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/your_normal_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/app/modules/health_metrics/views/your_normal_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/your_normal_parts.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';

/// Health metrics › Your normal: each overnight signal against the user's own
/// usual band, and the 30-night chart of one opened signal.
class YourNormalView extends GetView<YourNormalController> {
  const YourNormalView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return TdScreen(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            const _BackBar(),
            ..._content(state),
            const Spacer(),
            TdNav(
              active: NavTab.trends,
              onTap: (tab) => Get.find<ShellNavController>().open(tab),
            ),
          ],
        ),
      );
    });
  }

  List<Widget> _content(YourNormalPageState state) {
    final note = switch (state) {
      YourNormalPageState.failed => HealthMetricsCopy.cloudIsQuiet,
      YourNormalPageState.offline =>
        controller.savedCopyClock == null
            ? HealthMetricsCopy.cloudIsQuiet
            : HealthMetricsCopy.lastSeen(controller.savedCopyClock!),
      _ => null,
    };
    return [
      ...switch (state) {
        YourNormalPageState.loading => const [
          HealthMetricsHeroSkeleton(),
          HealthMetricsChartSkeleton(),
          HealthMetricsDotsSkeleton(),
        ],
        YourNormalPageState.failed => [
          HealthMetricsBanner(
            failed: true,
            title: YourNormalCopy.unavailable,
            subtitle: HealthMetricsCopy.noAnswer,
            onRetry: controller.retry,
          ),
          const HealthMetricsDashedBox(
            height: 180,
            title: HealthMetricsCopy.nothingToShow,
            subtitle: HealthMetricsCopy.tryAgain,
          ),
        ],
        YourNormalPageState.offline => [
          HealthMetricsBanner(
            failed: false,
            title: HealthMetricsCopy.offlineTitle,
            subtitle: HealthMetricsCopy.showingSync(
              controller.savedCopyClock ?? HealthMetricsCopy.dash,
            ),
            onRetry: controller.retry,
          ),
          // The saved copy is drawn lighter, as OpenPencil shows a cached day.
          Opacity(opacity: HealthMetricsCopy.cachedFade, child: _hero(state)),
          Opacity(opacity: HealthMetricsCopy.cachedFade, child: _dots(state)),
        ],
        YourNormalPageState.buildingBaseline => [
          _hero(state),
          YourNormalRangesCard(controller: controller, building: true),
          _dots(state),
        ],
        YourNormalPageState.rangeExpanded => [_hero(state), _expanded()],
        YourNormalPageState.ranges => [
          _hero(state),
          YourNormalRangesCard(controller: controller),
          _dots(state),
        ],
      },
      if (note != null) HealthMetricsNote(text: note),
    ];
  }

  Widget _hero(YourNormalPageState state) {
    final building = state == YourNormalPageState.buildingBaseline;
    final caption = switch (state) {
      YourNormalPageState.buildingBaseline => YourNormalCopy.captionBuilding,
      YourNormalPageState.offline => YourNormalCopy.savedCaption(
        controller.savedCopyClock ?? HealthMetricsCopy.dash,
      ),
      _ => YourNormalCopy.captionToday,
    };
    final value = building
        ? controller.baselineNights
        : controller.inRangeCount;
    final unit = building
        ? YourNormalCopy.ofNights(controller.baselineOf)
        : YourNormalCopy.ofSignals(controller.signalCount);
    final chip = building
        ? const MetricChipSpec(
            label: YourNormalCopy.chipLearning,
            tone: MetricChipTone.well,
          )
        : controller.allNormal
        ? const MetricChipSpec(
            label: YourNormalCopy.chipAllNormal,
            icon: TdIcons.check,
            tone: MetricChipTone.accent,
          )
        : null;
    return HealthMetricsHero(
      caption: caption,
      dayHeader: '',
      value: '$value',
      unit: unit,
      chip: chip,
    );
  }

  Widget _expanded() => YourNormalExpandedCard(controller: controller);

  Widget _dots(YourNormalPageState state) {
    final building = state == YourNormalPageState.buildingBaseline;
    final counted = building
        ? controller.baselineNights.clamp(0, 30)
        : controller.countedNights.clamp(0, 30);
    final partial = building
        ? 0
        : controller.partialNights.clamp(0, 30 - counted);
    final filled = building ? counted + 1 : 0;
    return MetricDotsCard(
      caption: building
          ? YourNormalCopy.dotsBuildingCaption
          : YourNormalCopy.dotsCaption,
      legend: building
          ? const [(label: YourNormalCopy.legendCounted, kind: DotKind.good)]
          : const [
              (label: YourNormalCopy.legendCounted, kind: DotKind.good),
              (label: YourNormalCopy.legendPartial, kind: DotKind.fair),
            ],
      dots: [
        for (var index = 0; index < 30; index++)
          if (building && index == 0)
            DotKind.pending
          else if (index < filled || (!building && index < counted))
            DotKind.good
          else if (!building && index < counted + partial)
            DotKind.fair
          else
            DotKind.empty,
      ],
    );
  }
}

/// The 42 px bar above the page: back, title and info.
class _BackBar extends StatelessWidget {
  const _BackBar();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 42,
      child: Row(
        spacing: TdSize.sp10,
        children: [
          TdIconButton(
            icon: TdIcons.chevronLeft,
            onPressed: () => Get.back<void>(),
          ),
          Expanded(
            child: Text(
              YourNormalCopy.title,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ),
          const TdIconButton(icon: TdIcons.info),
        ],
      ),
    );
  }
}
