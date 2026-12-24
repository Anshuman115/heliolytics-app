// ignore_for_file: deprecated_member_use

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_big_number.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/components/td_top_bar.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/modules/health_metrics/controllers/metric_band.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/metric_links.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';

/// The page both health metric rows share: the top bar, the metric switcher,
/// the period control, the row's own content and the bottom nav.
class HealthMetricsShell extends StatelessWidget {
  const HealthMetricsShell({
    super.key,
    required this.status,
    this.statusMuted = false,
    required this.switcher,
    required this.dayKey,
    this.period,
    required this.content,
    this.onInfo,
  });

  final String status;

  /// Draws the sync dot in `dim` for the states that have nothing to sync.
  final bool statusMuted;

  final List<String> switcher;

  /// The day a switcher chip or arrow opens its neighbour for.
  final String dayKey;

  /// The period tiles above the row's content; null draws none.
  final Widget? period;

  final Widget content;
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    return TdScreen(
      bottom: TdNav(
        active: NavTab.trends,
        onTap: (tab) => Get.find<ShellNavController>().open(tab),
      ),
      child: Column(
        spacing: TdSize.sp10,
        children: [
          TdTopBar(
            kind: TopBarKind.trends,
            title: HealthMetricsCopy.pageTitle,
            status: status,
            statusDotColor: statusMuted ? context.td.dim : null,
            onInfo: onInfo,
          ),
          MetricSwitcher(labels: switcher, dayKey: dayKey),
          if (period case final tiles?) tiles,
          content,
        ],
      ),
    );
  }
}

/// The three metric chips OpenPencil draws between two 28 px arrows. The
/// arrows and the outer chips open the neighbour on their side; the selected
/// chip stays where it is.
class MetricSwitcher extends StatelessWidget {
  const MetricSwitcher({super.key, required this.labels, required this.dayKey});

  final List<String> labels;

  /// The day the neighbour opens for.
  final String dayKey;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 31,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _Arrow(
            icon: TdIcons.chevronLeft,
            label: HealthMetricsCopy.previousMetric,
            onTap: _opening(HealthMetricsCopy.switcherPrevious),
          ),
          for (var index = 0; index < labels.length; index++)
            _chip(
              context,
              labels[index],
              index == HealthMetricsCopy.switcherSelected,
              index == HealthMetricsCopy.switcherSelected
                  ? null
                  : _opening(index),
            ),
          _Arrow(
            icon: TdIcons.chevronRight,
            label: HealthMetricsCopy.nextMetric,
            onTap: _opening(HealthMetricsCopy.switcherNext),
          ),
        ],
      ),
    );
  }

  VoidCallback _opening(int index) =>
      () => openMetric(labels[index], dayKey);

  Widget _chip(
    BuildContext context,
    String label,
    bool selected,
    VoidCallback? onTap,
  ) {
    final td = context.td;
    return TdTap(
      selected: selected,
      onTap: onTap,
      child: Container(
        height: 31,
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp7,
          horizontal: TdSize.sp12,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? td.navon : td.well,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            fontWeight: selected ? TdWeight.fwBold : TdWeight.fwMedium,
            color: selected ? td.ac : td.mut,
          ),
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdTap(
      label: label,
      onTap: onTap,
      child: Container(
        width: TdSize.sp28,
        height: TdSize.sp28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: td.well,
          borderRadius: BorderRadius.circular(TdSize.rTile),
        ),
        child: Icon(icon, size: TdSize.sp14, color: td.mut),
      ),
    );
  }
}

/// The first [count] of the Day/W/M/6M/Y tiles. The Day tile of a row the server has no single day for is drawn
/// locked and ignores taps.
class MetricPeriodControl extends StatelessWidget {
  const MetricPeriodControl({
    super.key,
    required this.selected,
    required this.onChanged,
    this.dayLocked = false,
    this.count,
  });

  /// The selected tile's index in [HealthMetricsCopy.periods].
  final int selected;

  /// Draws the 10 px lock on the Day tile for a row that only reads one day.
  final bool dayLocked;

  /// Handles a tap on an unlocked tile.
  final ValueChanged<int> onChanged;

  /// How many tiles the page can serve, from Day on; null draws all five.
  final int? count;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: TdSize.sp40,
      padding: const EdgeInsets.all(TdSize.sp4),
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Row(
        spacing: TdSize.sp4,
        children: [
          for (
            var index = 0;
            index < (count ?? HealthMetricsCopy.periods.length);
            index++
          )
            Expanded(
              child: _tile(context, HealthMetricsCopy.periods[index], index),
            ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, String label, int index) {
    final td = context.td;
    final isSelected = index == selected;
    final isLocked = dayLocked && index == HealthMetricsCopy.periodDay;
    final text = Text(
      label,
      maxLines: 1,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsBody,
        fontWeight: TdWeight.fwBold,
        color: isSelected ? td.card : td.mut,
      ),
    );
    return TdTap(
      selected: isSelected,
      onTap: isLocked ? null : () => onChanged(index),
      child: Container(
        height: TdSize.sp32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? td.ink : null,
          borderRadius: BorderRadius.circular(TdSize.rMd),
        ),
        child: isLocked
            ? Row(
                mainAxisSize: MainAxisSize.min,
                spacing: TdSize.sp3,
                children: [
                  Icon(TdIcons.lock, size: TdSize.sp10, color: td.dim),
                  text,
                ],
              )
            : text,
      ),
    );
  }
}

/// `‹ MON 30 NOV ›` on a hero's caption row. The left half of the text moves
/// to the day before; the right half moves to the day after and stops, drawn
/// dim, when [atEnd] says the page is on today.
class HealthMetricsDateNav extends StatelessWidget {
  const HealthMetricsDateNav({
    super.key,
    required this.label,
    required this.onPrevious,
    required this.onNext,
    this.atEnd = false,
  });

  final String label;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final bool atEnd;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsXs,
      fontWeight: TdWeight.fwRegular,
      color: td.mut,
      letterSpacing: 1,
    );
    return Stack(
      alignment: Alignment.center,
      children: [
        Text.rich(
          TextSpan(
            style: style,
            children: [
              TextSpan(text: '${HealthMetricsCopy.dayOpen}$label'),
              TextSpan(
                text: HealthMetricsCopy.dayClose,
                style: atEnd ? style.copyWith(color: td.dim) : null,
              ),
            ],
          ),
          maxLines: 1,
        ),
        Positioned.fill(
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  label: HealthMetricsCopy.previousDayLabel,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onPrevious,
                  ),
                ),
              ),
              Expanded(
                child: Semantics(
                  button: atEnd ? null : true,
                  label: atEnd ? null : HealthMetricsCopy.nextDayLabel,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: atEnd ? null : onNext,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The W or M view of a day page: the mean of the days that have a value and
/// one bar per day, ending on [endKey].
class MetricSpanSection extends StatelessWidget {
  const MetricSpanSection({
    super.key,
    required this.label,
    required this.endKey,
    required this.days,
    required this.values,
    required this.format,
    required this.unit,
    required this.icon,
  });

  final String label;
  final String endKey;
  final int days;

  /// The day keys that have a value; a day left out is a gap.
  final Map<String, double> values;

  final String Function(double) format;
  final String unit;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final start = shiftDayKey(endKey, 1 - days);
    final from = HealthMetricsCopy.shortDate(start);
    final to = HealthMetricsCopy.shortDate(endKey);
    final bars = [
      for (var day = 0; day < days; day++) values[shiftDayKey(start, day)],
    ];
    final present = bars.whereType<double>().toList();
    final average = present.isEmpty
        ? null
        : present.reduce((a, b) => a + b) / present.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        HealthMetricsHero(
          caption:
              '$label${HealthMetricsCopy.dot}'
              '${days == 7 ? HealthMetricsCopy.lastSevenDays : HealthMetricsCopy.lastThirtyDays}',
          dayHeader: HealthMetricsCopy.dateSpan(from, to),
          value: average == null ? null : format(average),
          unit: '$unit ${HealthMetricsCopy.avgPerDay}',
          chip: MetricChipSpec(
            label: HealthMetricsCopy.daysCount(present.length, days),
            icon: icon,
            tone: MetricChipTone.well,
          ),
          dashed: average == null,
        ),
        MetricRangeBarsCard(
          caption: HealthMetricsCopy.byDay,
          values: bars,
          startLabel: from,
          endLabel: to,
          footnote: HealthMetricsCopy.gapsReadings,
        ),
      ],
    );
  }
}

/// The bars of a range page: one bar per day, night or week, scaled to the
/// tallest value, with the range's first and last date under them. A null
/// value is a gap drawn as the faint track, never a zero bar. The last bar is
/// the accent when it has a value and the tallest bar is dark.
class MetricRangeBarsCard extends StatelessWidget {
  const MetricRangeBarsCard({
    super.key,
    required this.caption,
    required this.values,
    required this.startLabel,
    required this.endLabel,
    required this.footnote,
  });

  final String caption;

  /// One value per bar, oldest first; null for a bar with no reading.
  final List<double?> values;

  final String startLabel;
  final String endLabel;

  /// The line under the dates, saying what a gap means.
  final String footnote;

  static const double chartHeight = 86;
  static const double stubHeight = 4;
  static const double gapHeight = 3;

  /// The key of the bar at [index], for tests.
  static Key barKey(int index) => ValueKey('metric-range-bar-$index');

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    var peak = -1;
    var tallest = 0.0;
    for (var index = 0; index < values.length; index++) {
      final value = values[index];
      if (value != null && value > tallest) {
        tallest = value;
        peak = index;
      }
    }
    final last = values.length - 1;
    TextStyle caps(double size) => TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: size,
      fontWeight: TdWeight.fwMedium,
      color: td.mut,
    );
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Text(
            caption,
            style: caps(TdSize.fsCaption).copyWith(letterSpacing: 1),
          ),
          SizedBox(
            height: chartHeight,
            child: Row(
              spacing: values.length > 30 ? TdSize.sp2 : TdSize.sp3,
              children: [
                for (var index = 0; index < values.length; index++)
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        key: barKey(index),
                        height: _height(values[index], tallest),
                        decoration: BoxDecoration(
                          color: values[index] == null
                              ? td.line
                              : index == last
                              ? td.ac
                              : index == peak
                              ? td.dg
                              : td.df,
                          borderRadius: BorderRadius.circular(TdSize.rBar),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                startLabel,
                style: caps(
                  TdSize.fsXs,
                ).copyWith(fontWeight: TdWeight.fwSemibold),
              ),
              Text(
                endLabel,
                style: caps(
                  TdSize.fsXs,
                ).copyWith(fontWeight: TdWeight.fwSemibold),
              ),
            ],
          ),
          Text(
            footnote,
            style: caps(TdSize.fsSm).copyWith(fontWeight: TdWeight.fwRegular),
          ),
        ],
      ),
    );
  }

  double _height(double? value, double tallest) {
    if (value == null || tallest <= 0) return gapHeight;
    return (value / tallest * chartHeight)
        .clamp(stubHeight, chartHeight)
        .toDouble();
  }
}

/// The colour treatment of the chip beside a metric number.
enum MetricChipTone { accent, well }

/// The chip beside a metric number: its words, its icon and its tone.
class MetricChipSpec {
  const MetricChipSpec({required this.label, this.icon, required this.tone});

  final String label;

  /// The 13 px icon before the label; null for a chip of words alone.
  final IconData? icon;

  final MetricChipTone tone;
}

/// The two lines above a row's body: the caption with its time, the day
/// header, and the number with its unit or its first-night dashes.
class HealthMetricsHero extends StatelessWidget {
  const HealthMetricsHero({
    super.key,
    required this.caption,
    required this.dayHeader,
    this.trailing,
    this.value,
    this.unit,
    this.chip,
    this.dashed = false,
    this.measure = true,
  });

  final String caption;
  final String dayHeader;

  /// Replaces the day header text on the caption row, e.g. the day detail's
  /// tappable date nav.
  final Widget? trailing;

  /// The number, or null when [dashed] stands in for it.
  final String? value;

  final String? unit;
  final MetricChipSpec? chip;

  /// Draws six dashes in place of a number the server does not have yet.
  final bool dashed;

  /// Whether the number and the chip are measured to pick the text size. A
  /// row whose number is always short can skip it, which keeps its page free
  /// of layout callbacks for the screen's intrinsic measurement.
  final bool measure;

  /// The two number sizes OpenPencil picks: the display size while the number and
  /// its pill fit the 328 px row, the smaller one when they would not.
  static const double _bigValue = TdSize.fsDisplay;
  static const double _smallValue = TdSize.fsNum68;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp2,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              caption,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwMedium,
                color: td.mut,
              ),
            ),
            trailing ??
                Text(
                  dayHeader,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsXs,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                    letterSpacing: 1,
                  ),
                ),
          ],
        ),
        if (dashed)
          SizedBox(
            height: _bigValue,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const _DashedNumber(),
                if (chip != null) MetricPill(chip: chip!),
              ],
            ),
          )
        else if (!measure)
          _valueRow(td, _bigValue)
        else
          Builder(
            builder: (context) {
              final width = MediaQuery.sizeOf(context).width - _pagePadding;
              final size = _fits(width, value ?? '', chip, unit)
                  ? _bigValue
                  : _smallValue;
              return _valueRow(td, size);
            },
          ),
      ],
    );
  }

  Widget _valueRow(TdColors td, double size) => SizedBox(
    height: size,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp5,
              children: [
                TdBigNumber(
                  value: value ?? '',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: size,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                    height: 1,
                    letterSpacing: _numberTracking,
                  ),
                ),
                if (unit != null)
                  Text(
                    unit!,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwSemibold,
                      color: td.mut,
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (chip != null)
          Padding(
            padding: const EdgeInsets.only(bottom: TdSize.sp5),
            child: MetricPill(chip: chip!),
          ),
      ],
    ),
  );

  /// OpenPencil tracks the big number tight; the fit check measures that width.
  static const double _numberTracking = -4;

  /// The page's left and right padding, taken out of the screen width.
  static const double _pagePadding = TdSize.sp32;

  /// Whether the number, its unit and the pill fit the row at the big size.
  bool _fits(double width, String label, MetricChipSpec? chip, String? unit) {
    final valueWidth = _textWidth(
      label,
      _bigValue,
      FontWeight.w700,
      letterSpacing: _numberTracking,
    );
    final unitWidth = unit == null
        ? 0.0
        : TdSize.sp5 + _textWidth(unit, TdSize.fsBody, FontWeight.w600);
    final chipWidth = chip == null
        ? 0.0
        : TdSize.sp12 * 2 +
              TdSize.sp13 +
              TdSize.sp5 +
              _textWidth(chip.label, TdSize.fsSm, FontWeight.w700);
    return valueWidth + TdSize.sp12 + unitWidth + chipWidth <= width;
  }

  static double _textWidth(
    String text,
    double size,
    FontWeight weight, {
    double letterSpacing = 0,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: size,
          fontWeight: weight,
          letterSpacing: letterSpacing,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
}

/// Six 20 x 6 dashes standing in for the number before the first night.
class _DashedNumber extends StatelessWidget {
  const _DashedNumber();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp6,
      children: [
        for (var index = 0; index < 6; index++)
          Container(
            width: TdSize.sp20,
            height: TdSize.sp6,
            decoration: BoxDecoration(
              color: td.dl,
              borderRadius: BorderRadius.circular(TdSize.rBarLg),
            ),
          ),
      ],
    );
  }
}

/// The chip beside a metric number, in the OpenPencil's 31 px height.
class MetricPill extends StatelessWidget {
  const MetricPill({super.key, required this.chip});

  final MetricChipSpec chip;

  @override
  Widget build(BuildContext context) {
    return TdPill(
      label: chip.label,
      icon: chip.icon,
      size: PillSize.regular,
      tone: switch (chip.tone) {
        MetricChipTone.accent => PillTone.accent,
        MetricChipTone.well => PillTone.well,
      },
    );
  }
}

/// The 30 small dots under a row, ten to a line, with their legend.
class MetricDotsCard extends StatelessWidget {
  const MetricDotsCard({
    super.key,
    required this.legend,
    required this.dots,
    this.caption = HealthMetricsCopy.lastThirtyDays,
  });

  /// The three keys above the grid: a 10 px dot and its word.
  final List<({String label, DotKind kind})> legend;

  final List<DotKind> dots;

  /// The card's head, e.g. `LAST 30 NIGHTS`.
  final String caption;

  static const int _perLine = 10;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp10,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                caption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: td.mut,
                  letterSpacing: 1,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              const Spacer(),
              for (var index = 0; index < legend.length; index++) ...[
                if (index > 0) const SizedBox(width: TdSize.sp10),
                TdDot(kind: legend[index].kind, size: TdSize.sp10),
                const SizedBox(width: TdSize.sp5),
                Text(
                  legend[index].label,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                    height: 15 / TdSize.fsSm,
                  ),
                ),
              ],
            ],
          ),
          Column(
            spacing: TdSize.sp8,
            children: [
              for (var start = 0; start < dots.length; start += _perLine)
                Row(
                  spacing: TdSize.sp8,
                  children: [
                    for (final kind in dots.skip(start).take(_perLine))
                      TdDot(kind: kind),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The failure and saved-copy notices: an icon tile, two lines and a retry.
class HealthMetricsBanner extends StatelessWidget {
  const HealthMetricsBanner({
    super.key,
    required this.failed,
    required this.title,
    required this.subtitle,
    required this.onRetry,
    this.icon,
    this.actionLabel,
    this.prominent = false,
  });

  /// The accent notice of a failed request; false draws the saved-copy one.
  final bool failed;

  final String title;
  final String subtitle;
  final VoidCallback onRetry;

  /// Overrides the notice icon; null keeps the failure or wifi icon.
  final IconData? icon;

  /// Overrides the action's word. Null keeps `Retry`.
  final String? actionLabel;

  /// Draws the larger notice the metric detail frames use: a 24 px icon, a
  /// body-size title and a 37 px action.
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.all(
        TdSize.sp12,
      ).copyWith(right: TdSize.sp14, left: TdSize.sp14),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: failed ? td.onac : td.ac,
              borderRadius: BorderRadius.circular(TdSize.rTile),
            ),
            child: Icon(
              icon ?? (failed ? TdIcons.triangleAlert : TdIcons.wifiOff),
              size: prominent ? TdSize.sp24 : 22,
              color: failed ? td.ac : td.onac,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: prominent ? TdSize.fsBody : TdSize.fsTitleSm,
                    fontWeight: TdWeight.fwBold,
                    color: failed ? td.onac : td.ink,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    color: failed ? td.onac : td.mut,
                  ),
                ),
              ],
            ),
          ),
          if (prominent)
            TdTap(
              onTap: onRetry,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: TdSize.sp10,
                  horizontal: TdSize.sp16,
                ),
                decoration: BoxDecoration(
                  color: td.ink,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
                child: Text(
                  actionLabel ?? HealthMetricsCopy.retry,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwBold,
                    color: td.bg,
                  ),
                ),
              ),
            )
          else
            TdPill(
              label: actionLabel ?? HealthMetricsCopy.retry,
              tone: PillTone.ink,
              size: PillSize.compact,
              onTap: onRetry,
            ),
        ],
      ),
    );
  }
}

/// The open dashed box that stands in for a card with nothing to draw.
class HealthMetricsDashedBox extends StatelessWidget {
  const HealthMetricsDashedBox({
    super.key,
    required this.height,
    required this.title,
    this.subtitle,
    this.action,
  });

  final double height;
  final String title;

  /// The second line, or null when OpenPencil draws only the title.
  final String? subtitle;

  /// The pill under the second line, e.g. the longer range a pair needs.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: height,
      child: DottedBorder(
        options: RoundedRectDottedBorderOptions(
          radius: const Radius.circular(TdSize.r22),
          strokeWidth: 1.5,
          color: td.dl,
          dashPattern: const [3.0833, 3.0833],
          padding: EdgeInsets.zero,
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: TdSize.sp8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: TdSize.sp6,
                children: [
                  for (var index = 0; index < 9; index++)
                    Container(
                      width: 18,
                      height: 3,
                      decoration: BoxDecoration(
                        color: td.df,
                        borderRadius: BorderRadius.circular(TdSize.rBar),
                      ),
                    ),
                ],
              ),
              Text(
                title,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                  ),
                ),
              if (action != null) action!,
            ],
          ),
        ),
      ),
    );
  }
}

/// The hand note under a row's cards, or nothing while the server has no
/// line for the day.
class HealthMetricsNote extends StatelessWidget {
  const HealthMetricsNote({super.key, this.text});

  final String? text;

  @override
  Widget build(BuildContext context) {
    final note = text;
    if (note == null || note.isEmpty) return const SizedBox.shrink();
    return TdHandNote(note);
  }
}

/// The hero's two placeholder blocks while the day loads.
class HealthMetricsHeroSkeleton extends StatelessWidget {
  const HealthMetricsHeroSkeleton({super.key, this.color});

  /// Overrides every bar's fill; null keeps `well`.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final fill = color ?? td.well;
    Widget block(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(TdSize.r8),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp10,
        children: [
          TdSkeleton(
            width: 120,
            height: TdSize.sp11,
            radius: TdSize.rPill,
            color: color,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [block(150, 70), block(96, 32)],
          ),
        ],
      ),
    );
  }
}

/// The card skeleton with twelve bars and a track, used while loading.
class HealthMetricsChartSkeleton extends StatelessWidget {
  const HealthMetricsChartSkeleton({super.key, this.color});

  /// Overrides every bar's fill; null keeps `well`.
  final Color? color;

  static const List<double> _heights = [
    40,
    62,
    30,
    74,
    55,
    88,
    46,
    66,
    38,
    70,
    58,
    80,
  ];

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        spacing: TdSize.sp10,
        children: [
          SizedBox(
            height: 100,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp6,
              children: [
                for (final height in _heights)
                  Expanded(
                    child: Container(
                      height: height,
                      decoration: BoxDecoration(
                        color: color ?? td.well,
                        borderRadius: BorderRadius.circular(TdSize.rSm),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          TdSkeleton(
            width: 288,
            height: TdSize.sp10,
            radius: TdSize.rPill,
            color: color,
          ),
        ],
      ),
    );
  }
}

/// The dots card with its head bar and thirty empty dots.
class HealthMetricsDotsSkeleton extends StatelessWidget {
  const HealthMetricsDotsSkeleton({super.key, this.color});

  /// Overrides the head bar's fill; null keeps `well`.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp10,
        children: [
          TdSkeleton(
            width: 110,
            height: TdSize.sp11,
            radius: TdSize.rPill,
            color: color,
          ),
          Column(
            spacing: TdSize.sp8,
            children: [
              for (var row = 0; row < 3; row++)
                Row(
                  spacing: TdSize.sp8,
                  children: [
                    for (var column = 0; column < 10; column++)
                      const TdDot(kind: DotKind.empty),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The 30 dot kinds for a set of seven day totals: a filled dot for a met
/// aim, a ring for close, a pale dot for low, a hollow dot for a day with no
/// reading, and the haloed accent on the day the page shows (a ring while
/// that day has no reading yet).
List<DotKind> healthMetricDots(List<HealthMetricBand?> bands) {
  final dots = <DotKind>[
    for (final band in bands)
      switch (band) {
        HealthMetricBand.met => DotKind.good,
        HealthMetricBand.close => DotKind.fair,
        HealthMetricBand.low => DotKind.low,
        null => DotKind.empty,
      },
  ];
  if (dots.isNotEmpty) {
    dots[dots.length - 1] = bands.last == null
        ? DotKind.pending
        : DotKind.today;
  }
  while (dots.length < 30) {
    dots.insert(0, DotKind.empty);
  }
  return dots;
}
