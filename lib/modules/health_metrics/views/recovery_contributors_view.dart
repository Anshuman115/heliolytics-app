// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/td_motion.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/chart_bounds.dart';
import 'package:heliolytics/core/widgets/chart_summary.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';
import 'package:heliolytics/core/widgets/components/td_back_bar.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/components/td_sheet_scope.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/components/td_verdict.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/modules/health_metrics/controllers/recovery_contributors_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/modules/health_metrics/views/recovery_contributors_copy.dart';

/// Health metrics › Recovery contributors: the day's readiness score and last
/// night's readings against normal, with one opened over its seven nights.
class RecoveryContributorsView extends GetView<RecoveryContributorsController> {
  const RecoveryContributorsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final note = switch (state) {
        RecoveryContributorsPageState.failed =>
          controller.phoneOffline
              ? RecoveryContributorsCopy.checkConnection
              : HealthMetricsCopy.cloudIsQuiet,
        RecoveryContributorsPageState.offline =>
          RecoveryContributorsCopy.savedCopy,
        _ => null,
      };
      final detail = state == RecoveryContributorsPageState.oneDetail;
      return TdSheetScope(
        open: detail,
        onClose: controller.closeDetail,
        child: TdScreen(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              TdBackBar(
                onBack: detail ? controller.closeDetail : null,
                title: detail
                    ? RecoveryContributorsCopy.label(
                        controller.detailRow?.name ?? '',
                        history: controller.isHistory,
                      )
                    : RecoveryContributorsCopy.title,
                padding: EdgeInsets.zero,
              ),
              ...switch (state) {
                RecoveryContributorsPageState.loading => const [
                  TdLoading(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: TdSize.sp10,
                      children: [_HeroSkeleton(), _ContributorsSkeleton()],
                    ),
                  ),
                ],
                RecoveryContributorsPageState.failed => [
                  HealthMetricsBanner(
                    failed: false,
                    prominent: true,
                    title: RecoveryContributorsCopy.couldNotLoad,
                    subtitle: RecoveryContributorsCopy.title,
                    icon: TdIcons.triangleAlert,
                    actionLabel: RecoveryContributorsCopy.retry,
                    onRetry: controller.retry,
                  ),
                  const _FailedHero(),
                  const _StatusCard(),
                  _NoteRow(note!),
                ],
                RecoveryContributorsPageState.offline => [
                  HealthMetricsBanner(
                    failed: false,
                    prominent: true,
                    title: HealthMetricsCopy.offlineTitle,
                    subtitle: RecoveryContributorsCopy.savedCopyAt(
                      controller.savedCopyClock ?? HealthMetricsCopy.dash,
                    ),
                    icon: TdIcons.wifiOff,
                    actionLabel: RecoveryContributorsCopy.retry,
                    onRetry: controller.retry,
                  ),
                  _HeroCard(controller: controller, note: note),
                  _ContributorsCard(controller: controller),
                ],
                RecoveryContributorsPageState.oneDetail => [
                  _DetailHeroCard(controller: controller, note: note),
                  _WeekCard(controller: controller),
                  _RelatedCard(controller: controller),
                ],
                RecoveryContributorsPageState.nine ||
                RecoveryContributorsPageState.someMissing => [
                  _HeroCard(controller: controller, note: note),
                  _ContributorsCard(controller: controller),
                ],
              },
            ],
          ),
        ),
      );
    });
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.controller, this.note});

  final RecoveryContributorsController controller;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final verdict = controller.verdict;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp4,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 53),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: TdSize.sp12,
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: TdSize.sp12,
                    runSpacing: TdSize.sp6,
                    children: [
                      Text(
                        controller.readiness?.toString() ??
                            RecoveryContributorsCopy.dash,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsNum56,
                          fontWeight: TdWeight.fwBold,
                          letterSpacing: -2,
                          height: 0.95,
                          color: td.ink,
                        ),
                      ),
                      if (verdict != null)
                        TdPill(
                          label: verdict.label,
                          icon: TdVerdict.arrowFor(verdict),
                          size: PillSize.action,
                        ),
                    ],
                  ),
                ),
                Text(
                  RecoveryContributorsCopy.of(
                    controller.servedCount,
                    controller.of,
                  ),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    height: 15 / TdSize.fsSm,
                    color: td.mut,
                  ),
                ),
              ],
            ),
          ),
          if (note != null) _NoteRow(note!),
        ],
      ),
    );
  }
}

class _ContributorsCard extends StatelessWidget {
  const _ContributorsCard({required this.controller});

  final RecoveryContributorsController controller;

  static const Map<String, IconData> _icons = {
    'hrv': TdIcons.activity,
    'sleeping_hr': TdIcons.heart,
    'sleep': TdIcons.moon,
    'hrv_balance': TdIcons.moonStar,
    'skin_temp': TdIcons.thermometer,
    'resp_rate': TdIcons.wind,
    'load': TdIcons.dumbbell,
    'blood_oxygen': TdIcons.droplet,
    'heart_settled': TdIcons.trendingDown,
  };

  @override
  Widget build(BuildContext context) {
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < controller.rows.length; index++)
            _row(context, controller.rows[index], first: index == 0),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, ContributorRow row, {required bool first}) {
    final td = context.td;
    final reading = row.hasReading;
    final caption = reading
        ? RecoveryContributorsCopy.effect(row.effect)
        : row.isLearning
        ? RecoveryContributorsCopy.learning(row.n ?? 0, 7)
        : RecoveryContributorsCopy.noReading;
    final name = Text(
      RecoveryContributorsCopy.label(row.name, history: controller.isHistory),
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsBodyLg,
        fontWeight: TdWeight.fwSemibold,
        color: reading ? td.ink : td.mut,
      ),
    );
    final value = reading
        ? Text(
            RecoveryContributorsCopy.value(row.name, row.value!),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwBold,
              color: td.ink,
            ),
          )
        : Container(
            width: 44,
            height: 8,
            decoration: BoxDecoration(
              color: td.dl,
              borderRadius: BorderRadius.circular(TdSize.rXs),
            ),
          );
    // Enlarged, the value drops under a name it no longer fits beside.
    final large = tdLargeText(context);
    return TdTap(
      onTap: reading ? () => controller.openDetail(row.name) : null,
      child: Container(
        constraints: const BoxConstraints(minHeight: 49),
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp8),
        foregroundDecoration: first
            ? null
            : BoxDecoration(
                border: Border(top: BorderSide(color: td.line)),
              ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: TdSize.sp12,
          children: [
            Icon(_icons[row.name], size: 18, color: reading ? td.acx : td.dim),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (large)
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: TdSize.sp12,
                      children: [name, value],
                    )
                  else
                    name,
                  if (caption != null)
                    Text(
                      caption,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsCaption,
                        fontWeight: TdWeight.fwRegular,
                        height: 14 / TdSize.fsCaption,
                        color: reading ? td.mut : td.dim,
                      ),
                    ),
                ],
              ),
            ),
            if (!large) value,
            const SizedBox(width: 0),
            SizedBox(width: 12, child: _StateDot(row: row)),
          ],
        ),
      ),
    );
  }
}

/// The 12 px dot at the row's end: filled for a better than usual reading, a
/// ring for a normal one, pale for an off one, hollow while it has no reading.
class _StateDot extends StatelessWidget {
  const _StateDot({required this.row});

  final ContributorRow row;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final fill = switch (row.effect) {
      ContributorEffect.helping => td.dg,
      ContributorEffect.holdingBackALittle ||
      ContributorEffect.holdingBack => td.dl,
      _ => null,
    };
    final stroke = switch (row.effect) {
      ContributorEffect.normal => td.df,
      null when !row.hasReading => td.dl,
      _ => null,
    };
    if (fill == null && stroke == null) {
      return row.hasReading && row.effect == null
          ? const SizedBox.shrink()
          : Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: td.dl, width: 1.5),
              ),
            );
    }
    return Center(
      child: Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: fill,
          border: stroke == null ? null : Border.all(color: stroke, width: 1.5),
        ),
      ),
    );
  }
}

class _DetailHeroCard extends StatelessWidget {
  const _DetailHeroCard({required this.controller, this.note});

  final RecoveryContributorsController controller;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final row = controller.detailRow;
    final effect = RecoveryContributorsCopy.effect(row?.effect);
    final pill = effect == null
        ? null
        : TdPill(
            label: effect,
            // An arrow only for the effect it is true of.
            icon: row?.effect == ContributorEffect.helping
                ? TdIcons.arrowUpRight
                : null,
            size: PillSize.action,
          );
    final stacked = tdLargeText(context);
    final reading = row?.value == null
        ? null
        : RecoveryContributorsCopy.reading(row!.name, row.value!);
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          _CaptionRow(
            caption: RecoveryContributorsCopy.detailCaption(
              row?.name ?? '',
              history: controller.isHistory,
            ),
            value: RecoveryContributorsCopy.dayLabel(controller.dayKey.value),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 91),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: TdSize.sp6,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.bottomLeft,
                          child: Text(
                            reading?.number ?? RecoveryContributorsCopy.dash,
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsHero,
                              fontWeight: TdWeight.fwBold,
                              letterSpacing: -5,
                              height: 0.95,
                              color: td.ink,
                            ),
                          ),
                        ),
                      ),
                      if (reading != null && reading.unit.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: TdSize.sp6),
                          child: Text(
                            reading.unit,
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsTitleSm,
                              fontWeight: TdWeight.fwSemibold,
                              color: td.mut,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (pill != null && !stacked)
                  Padding(
                    padding: const EdgeInsets.only(left: TdSize.sp8),
                    child: pill,
                  ),
              ],
            ),
          ),
          if (pill != null && stacked)
            Align(alignment: Alignment.centerLeft, child: pill),
          if (note != null) _NoteRow(note!),
        ],
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.controller});

  final RecoveryContributorsController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final low = controller.detailLow;
    final high = controller.detailHigh;
    final row = controller.detailRow;
    final name = row?.name ?? '';
    final values = row?.series7 ?? const <double?>[];
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          _CaptionRow(
            caption: RecoveryContributorsCopy.weekCaption,
            value: low != null && high != null
                ? RecoveryContributorsCopy.usualBand(name, low, high)
                : null,
          ),
          ChartSummary(
            label: RecoveryContributorsCopy.weekSummary(
              name,
              values,
              history: controller.isHistory,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp8,
              children: [
                SizedBox(
                  height: _WeekPlot.height,
                  child: _WeekPlot(
                    // Another contributor or day starts still.
                    key: ValueKey((name, controller.dayKey.value)),
                    values: values,
                    low: low,
                    high: high,
                    aroundZero: controller.detailIsDeviation,
                  ),
                ),
                Row(
                  children: [
                    for (final weekday in controller.detailWeekdays)
                      Expanded(
                        child: Text(
                          RecoveryContributorsCopy.weekday(weekday),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsCaption,
                            fontWeight: TdWeight.fwRegular,
                            color: td.mut,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One bar per night over the usual band, each centred in its share of the
/// width, as its weekday below is.
class _WeekPlot extends StatelessWidget {
  const _WeekPlot({
    super.key,
    required this.values,
    this.low,
    this.high,
    this.aroundZero = false,
  });

  static const double height = 110;
  static const double _barWidth = 24;

  /// A measured zero, and the least height of any other value above it.
  static const double _zeroBar = 4;
  static const double _minBar = 6;
  static const double _minBand = 8;
  static const Duration _moveTime = Duration(milliseconds: 180);

  final List<double?> values;
  final double? low;
  final double? high;

  /// True for a deviation series: bars grow up from a zero line when positive
  /// and down from it when negative.
  final bool aroundZero;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final (bottom, top) = _domain();
    double y(double value) => (top - value) / (top - bottom) * height;
    final base = aroundZero ? y(0) : height;
    final bandLow = low;
    final bandHigh = high;
    return LayoutBuilder(
      builder: (context, constraints) {
        final slot = constraints.maxWidth / values.length;
        return Stack(
          children: [
            if (bandLow != null && bandHigh != null)
              Positioned(
                left: 0,
                right: 0,
                top: y(bandHigh),
                height: (y(bandLow) - y(bandHigh)).clamp(_minBand, height),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: td.well,
                    borderRadius: BorderRadius.circular(TdSize.rMd),
                  ),
                ),
              ),
            if (aroundZero)
              Positioned(
                left: 0,
                right: 0,
                top: base,
                height: 1,
                child: ColoredBox(color: td.line),
              ),
            for (final (index, value) in values.indexed)
              if (value != null)
                _bar(context, index, value, slot, base, y(value)),
          ],
        );
      },
    );
  }

  Widget _bar(
    BuildContext context,
    int index,
    double value,
    double slot,
    double base,
    double end,
  ) {
    final td = context.td;
    final length = (end - base).abs().clamp(
      value == 0 ? _zeroBar : _minBar,
      height,
    );
    return AnimatedPositioned(
      key: ValueKey(index),
      duration: tdMotion(context, _moveTime),
      curve: Curves.easeOut,
      left: slot * index + (slot - _barWidth) / 2,
      top: aroundZero && value < 0 ? base : base - length,
      width: _barWidth,
      height: length,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: index == values.length - 1 ? td.ac : td.df,
          borderRadius: BorderRadius.circular(TdSize.rSm),
        ),
      ),
    );
  }

  /// The values from the plot's bottom to its top. A deviation spans zero;
  /// with a usual band the band keeps the middle third until a night outside
  /// the frame widens it.
  (double, double) _domain() {
    final measured = values.nonNulls;
    if (aroundZero) {
      var bottom = 0.0;
      var top = 0.0;
      for (final value in [...measured, ?low, ?high]) {
        if (value < bottom) bottom = value;
        if (value > top) top = value;
      }
      return top == bottom ? (0, 1) : (bottom, top);
    }
    final (from, to) = (low, high);
    final span = from != null && to != null && to > from ? to - from : null;
    return chartLineBounds(
      measured,
      bandLow: from,
      bandHigh: to,
      minY: span == null ? null : from! - span * 4 / 3,
      maxY: span == null ? null : to! + span,
    );
  }
}

class _RelatedCard extends StatelessWidget {
  const _RelatedCard({required this.controller});

  final RecoveryContributorsController controller;

  static const List<String> _names = ['sleeping_hr', 'sleep'];

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final name in _names)
        for (final row in controller.rows)
          if (row.name == name) row,
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    final td = context.td;
    final stacked = tdStackedText(context);
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp4,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var index = 0; index < rows.length; index++)
            TdTap(
              onTap: rows[index].name == 'sleep'
                  ? controller.openSleep
                  : controller.openRestingHr,
              child: Container(
                constraints: const BoxConstraints(minHeight: TdTap.minReach),
                padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
                decoration: index == 0
                    ? null
                    : BoxDecoration(
                        border: Border(top: BorderSide(color: td.line)),
                      ),
                child: Row(
                  spacing: TdSize.sp12,
                  children: [
                    Icon(_icon(rows[index].name), size: 20, color: td.acx),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            RecoveryContributorsCopy.relatedLabel(
                              rows[index].name,
                            ),
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsBodyLg,
                              fontWeight: TdWeight.fwMedium,
                              color: td.ink,
                            ),
                          ),
                          if (stacked) _reading(td, rows[index]),
                        ],
                      ),
                    ),
                    if (!stacked) _reading(td, rows[index]),
                    Icon(
                      TdIcons.chevronRight,
                      size: TdSize.sp16,
                      color: td.mut,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _reading(TdColors td, ContributorRow row) {
    final value = _value(row);
    return Text(
      value == null
          ? RecoveryContributorsCopy.dash
          : RecoveryContributorsCopy.relatedValue(row.name, value),
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsBody,
        fontWeight: TdWeight.fwRegular,
        color: td.mut,
      ),
    );
  }

  double? _value(ContributorRow row) =>
      row.name == 'sleep' ? controller.sleepScore?.toDouble() : row.value;

  static IconData _icon(String name) => switch (name) {
    'sleeping_hr' => TdIcons.heart,
    'sleep' => TdIcons.moon,
    _ => TdIcons.circle,
  };
}

class _CaptionRow extends StatelessWidget {
  const _CaptionRow({required this.caption, this.value});

  final String caption;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 15),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: TdSize.sp8,
        children: [
          Text(
            caption,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              letterSpacing: TdSize.lsCaps,
              color: td.mut,
            ),
          ),
          if (value != null)
            Text(
              value!,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            ),
        ],
      ),
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow(this.note);

  final String note;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 30),
      child: Align(
        alignment: Alignment.centerRight,
        heightFactor: 1,
        child: TdHandNote(note),
      ),
    );
  }
}

class _FailedHero extends StatelessWidget {
  const _FailedHero();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                RecoveryContributorsCopy.recoveryCaption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  letterSpacing: TdSize.lsCaps,
                  color: td.mut,
                ),
              ),
              Text(
                RecoveryContributorsCopy.dash,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  color: td.mut,
                ),
              ),
            ],
          ),
          const _PendingNumber(width: 128),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp12,
        children: [
          Row(
            spacing: TdSize.sp4,
            children: [
              for (var index = 0; index < 11; index++)
                Expanded(
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: td.dl,
                      borderRadius: BorderRadius.circular(TdSize.rXs),
                    ),
                  ),
                ),
            ],
          ),
          Text(
            RecoveryContributorsCopy.nothingToShow,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBody,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingNumber extends StatelessWidget {
  const _PendingNumber({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 88,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp8,
          children: [
            for (var index = 0; index < 2; index++)
              Container(
                width: width,
                height: TdSize.sp16,
                decoration: BoxDecoration(
                  color: td.dl,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HeroSkeleton extends StatelessWidget {
  const _HeroSkeleton();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    Widget block(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: td.dl,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
    );
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Row(
        spacing: TdSize.sp12,
        children: [block(80, 46), block(70, 32)],
      ),
    );
  }
}

class _ContributorsSkeleton extends StatelessWidget {
  const _ContributorsSkeleton();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < 9; index++)
            Container(
              height: 45,
              padding: const EdgeInsets.symmetric(vertical: TdSize.sp11),
              foregroundDecoration: index == 0
                  ? null
                  : BoxDecoration(
                      border: Border(top: BorderSide(color: td.line)),
                    ),
              child: Row(
                spacing: TdSize.sp12,
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: td.dl, width: 1.5),
                    ),
                  ),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: TdSize.sp5,
                    children: [_bar(td.dl, 110, 10), _bar(td.dl, 70, 8)],
                  ),
                  const Spacer(),
                  _bar(td.dl, 44, 10),
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: td.dl, width: 1.5),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static Widget _bar(Color color, double width, double height) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(TdSize.rPill),
    ),
  );
}
