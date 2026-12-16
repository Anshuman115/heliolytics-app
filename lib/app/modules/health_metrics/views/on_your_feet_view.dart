// ignore_for_file: deprecated_member_use

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_list_row.dart';
import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/core/widgets/components/td_top_bar.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/core/widgets/td_screen.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/on_your_feet_controller.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/app/modules/health_metrics/views/on_your_feet_chart_card.dart';

/// Health metrics › On your feet: the day's time on feet, its posture mix by
/// hour, the longest sit or the off-wrist stretch, and the four posture rows.
class OnYourFeetView extends GetView<OnYourFeetController> {
  const OnYourFeetView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return TdScreen(
        child: Column(
          spacing: TdSize.sp10,
          children: [
            TdTopBar(
              kind: TopBarKind.trends,
              title: HealthMetricsCopy.pageTitle,
              status: state == OnYourFeetPageState.failed
                  ? HealthMetricsCopy.statusSyncError
                  : HealthMetricsCopy.statusThirtyDays,
              statusMuted: state == OnYourFeetPageState.failed,
            ),
            const MetricSwitcher(labels: OnYourFeetCopy.switcher),
            const MetricPeriodControl(),
            Expanded(child: _content(context, state)),
            TdNav(
              active: NavTab.trends,
              onTap: (tab) => Get.find<ShellNavController>().open(tab),
            ),
          ],
        ),
      );
    });
  }

  Widget _content(BuildContext context, OnYourFeetPageState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: _body(context, state),
    );
  }

  List<Widget> _body(BuildContext context, OnYourFeetPageState state) {
    return switch (state) {
      OnYourFeetPageState.loading => [
        _HeroSkeleton(
          caption: OnYourFeetCopy.caption,
          dayHeader: HealthMetricsCopy.dayHeader(controller.dayLabel),
        ),
        OnYourFeetChartCard(controller: controller, loading: true),
        const _RowsSkeleton(),
      ],
      OnYourFeetPageState.failed => [
        HealthMetricsBanner(
          failed: true,
          title: OnYourFeetCopy.unavailable,
          subtitle: HealthMetricsCopy.noAnswer,
          onRetry: controller.retry,
        ),
        const HealthMetricsDashedBox(
          height: 180,
          title: HealthMetricsCopy.nothingToShow,
          subtitle: HealthMetricsCopy.tryAgain,
        ),
        const HealthMetricsNote(text: HealthMetricsCopy.cloudIsQuiet),
      ],
      OnYourFeetPageState.noData => [_heroHeader(), const _NoDataCard()],
      OnYourFeetPageState.longSittingDay ||
      OnYourFeetPageState.strapOff ||
      OnYourFeetPageState.loaded => [
        _hero(state),
        OnYourFeetChartCard(controller: controller),
        _RowsCard(controller: controller),
        HealthMetricsNote(text: controller.note),
      ],
    };
  }

  Widget _hero(OnYourFeetPageState state) {
    final onFeet = controller.onFeetMin;
    final hero = HealthMetricsHero(
      caption: OnYourFeetCopy.caption,
      dayHeader: HealthMetricsCopy.dayHeader(controller.dayLabel),
      value: onFeet == null ? null : OnYourFeetCopy.duration(onFeet),
      unit: OnYourFeetCopy.unit,
    );
    if (state != OnYourFeetPageState.longSittingDay) return hero;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        hero,
        const Positioned(
          top: 17,
          right: 0,
          child: MetricPill(
            chip: MetricChipSpec(
              label: OnYourFeetCopy.chipLongSit,
              icon: TdIcons.armchair,
              tone: MetricChipTone.well,
            ),
          ),
        ),
      ],
    );
  }

  Widget _heroHeader() {
    return _HeroHeader(
      caption: OnYourFeetCopy.caption,
      dayHeader: HealthMetricsCopy.dayHeader(controller.dayLabel),
    );
  }
}

/// The caption and the day, without the number row.
class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.caption, required this.dayHeader});

  final String caption;
  final String dayHeader;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 14,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            caption,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: td.mut,
              letterSpacing: 1.3,
            ),
          ),
          Text(
            dayHeader,
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// The loading hero: the header, then one 220 x 62 block for the number.
class _HeroSkeleton extends StatelessWidget {
  const _HeroSkeleton({required this.caption, required this.dayHeader});

  final String caption;
  final String dayHeader;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp2,
      children: [
        _HeroHeader(caption: caption, dayHeader: dayHeader),
        Container(
          width: 220,
          height: 62,
          decoration: BoxDecoration(
            color: td.line,
            borderRadius: BorderRadius.circular(TdSize.r8),
          ),
        ),
      ],
    );
  }
}

/// The empty card: a dashed bar and the line OpenPencil draws with nothing recorded.
class _NoDataCard extends StatelessWidget {
  const _NoDataCard();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 280,
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp24,
          horizontal: TdSize.sp20,
        ),
        decoration: BoxDecoration(
          color: td.card,
          borderRadius: BorderRadius.circular(TdSize.rCard),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: TdSize.sp12,
            children: [
              SizedBox(
                width: 120,
                height: 16,
                child: DottedBorder(
                  options: RoundedRectDottedBorderOptions(
                    radius: const Radius.circular(TdSize.rPill),
                    strokeWidth: 1.5,
                    color: td.line,
                    dashPattern: const [3.0833, 3.0833],
                    padding: EdgeInsets.zero,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
              Text(
                OnYourFeetCopy.empty,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTitleSm,
                  fontWeight: TdWeight.fwRegular,
                  color: td.mut,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The four posture rows, from the day's totals.
class _RowsCard extends StatelessWidget {
  const _RowsCard({required this.controller});

  final OnYourFeetController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final rows = [
      (TdIcons.footprints, OnYourFeetCopy.rowWalking, controller.walkMin),
      (TdIcons.personStanding, OnYourFeetCopy.rowStanding, controller.standMin),
      (TdIcons.zap, OnYourFeetCopy.rowRunning, controller.runMin),
      (TdIcons.armchair, OnYourFeetCopy.rowSitting, controller.sitMin),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp8,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        children: [
          for (var index = 0; index < rows.length; index++)
            TdListRow(
              icon: rows[index].$1,
              label: rows[index].$2,
              value: OnYourFeetCopy.duration(rows[index].$3 ?? 0),
              first: index == 0,
            ),
        ],
      ),
    );
  }
}

/// The loading rows: four 18 px placeholders on the card.
class _RowsSkeleton extends StatelessWidget {
  const _RowsSkeleton();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    Widget block(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: td.line,
        borderRadius: BorderRadius.circular(TdSize.r8),
      ),
    );
    return Container(
      height: 150,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        spacing: TdSize.sp14,
        children: [
          for (var index = 0; index < 4; index++)
            SizedBox(
              height: 18,
              child: Row(
                spacing: TdSize.sp10,
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: td.line,
                      shape: BoxShape.circle,
                    ),
                  ),
                  block(90, 12),
                  const Spacer(),
                  block(44, 12),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
