// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/core/widgets/components/td_icon_button.dart';
import 'package:heliolytics/app/core/widgets/components/td_pill.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/breathing_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/breathing_copy.dart';

/// The page's back bar: back, the title, and the info sheet.
class BreathingBackBar extends StatelessWidget {
  const BreathingBackBar({super.key, required this.onInfo});

  final VoidCallback onInfo;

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
              BreathingCopy.title,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ),
          TdIconButton(icon: TdIcons.info, onPressed: onInfo),
        ],
      ),
    );
  }
}

/// The caption a card heads with, and the muted value at its right end.
class BreathingCaptionRow extends StatelessWidget {
  const BreathingCaptionRow({
    super.key,
    required this.caption,
    required this.value,
  });

  final String caption;
  final String value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 15,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            caption,
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              letterSpacing: TdSize.lsCaps,
              color: td.mut,
            ),
          ),
          Text(
            value,
            maxLines: 1,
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

/// The shared card shell: `card` fill, `rCard` corners and the 18/20
/// padding every OpenPencil card on this row draws.
class BreathingCard extends StatelessWidget {
  const BreathingCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: child,
    );
  }
}

/// The hero card: last night's rate, its band chip and the hand note.
class BreathingHeroCard extends StatelessWidget {
  const BreathingHeroCard({super.key, required this.controller, this.note});

  final BreathingController controller;

  /// The hand note at the foot; null draws no note.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final perHour = controller.perHour;
    final zone = controller.zone;
    return BreathingCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          BreathingCaptionRow(
            caption: BreathingCopy.lastNightCaption,
            value: perHour == null
                ? BreathingCopy.noSummary
                : controller.events == null
                ? BreathingCopy.dash
                : BreathingCopy.eventsCount(controller.events!),
          ),
          if (perHour == null)
            const BreathingPendingNumber()
          else
            SizedBox(
              height: 91,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: TdSize.sp6,
                children: [
                  Text(
                    BreathingCopy.perHour(perHour),
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsHero,
                      fontWeight: TdWeight.fwBold,
                      letterSpacing: -5,
                      height: 0.95,
                      color: td.ink,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: TdSize.sp6),
                    child: Text(
                      BreathingCopy.unit,
                      maxLines: 1,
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
          SizedBox(
            height: 32,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (perHour == null)
                  TdPill(
                    label: BreathingCopy.noDataChip,
                    icon: TdIcons.moon,
                    size: PillSize.action,
                    tone: PillTone.well,
                    fillColor: Colors.transparent,
                    labelColor: td.mut,
                  )
                else if (zone == NormalZone.high)
                  const TdPill(
                    label: BreathingCopy.aboveBandChip,
                    icon: TdIcons.arrowUpRight,
                    size: PillSize.action,
                    tone: PillTone.accent,
                  )
                else
                  const TdPill(
                    label: BreathingCopy.inBandChip,
                    icon: TdIcons.check,
                    size: PillSize.action,
                    tone: PillTone.accent,
                  ),
                if (note != null) TdHandNote(note!),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The no-data hero's two skeleton bars in place of the number.
class BreathingPendingNumber extends StatelessWidget {
  const BreathingPendingNumber({super.key});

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
                width: 128,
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

/// The band card: the personal band on the 0 to 10 scale and last night's
/// marker inside its halo.
class BreathingBandCard extends StatelessWidget {
  const BreathingBandCard({super.key, required this.controller});

  final BreathingController controller;

  @override
  Widget build(BuildContext context) {
    return BreathingCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          BreathingCaptionRow(
            caption: BreathingCopy.bandCaption,
            value: BreathingCopy.bandRange(
              controller.bandLow,
              controller.bandHigh,
            ),
          ),
          BreathingBandScale(controller: controller),
          SizedBox(
            height: 14,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final label in const [
                  BreathingCopy.scaleLow,
                  BreathingCopy.scaleHigh,
                ])
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwRegular,
                      color: context.td.dim,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The 0 to 10 track, the band's span on it and the haloed tonight dot.
class BreathingBandScale extends StatelessWidget {
  const BreathingBandScale({super.key, required this.controller});

  final BreathingController controller;

  static const double height = 34;
  static const double _trackHeight = 8;
  static const double _bandHeight = 16;
  static const double _dotSize = 20;
  static const double _haloSize = 28;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final low = controller.bandLow;
    final high = controller.bandHigh;
    final perHour = controller.perHour;
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          double at(double value) =>
              (value / BreathingController.axisMax) * width;
          final bandLeft = low == null ? 0.0 : at(low);
          final bandRight = high == null ? width : at(high);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: (height - _trackHeight) / 2,
                child: Container(
                  height: _trackHeight,
                  decoration: BoxDecoration(
                    color: td.well,
                    borderRadius: BorderRadius.circular(TdSize.rXs),
                  ),
                ),
              ),
              if (low != null && high != null)
                Positioned(
                  left: bandLeft,
                  width: (bandRight - bandLeft).clamp(0, width),
                  top: (height - _bandHeight) / 2,
                  child: Container(
                    height: _bandHeight,
                    decoration: BoxDecoration(
                      color: td.dl,
                      borderRadius: BorderRadius.circular(TdSize.rPill),
                    ),
                  ),
                ),
              if (perHour != null) ...[
                Positioned(
                  left: at(perHour) - _haloSize / 2,
                  top: (height - _haloSize) / 2,
                  child: Container(
                    width: _haloSize,
                    height: _haloSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: td.ac, width: 2),
                    ),
                  ),
                ),
                Positioned(
                  left: at(perHour) - _dotSize / 2,
                  top: (height - _dotSize) / 2,
                  child: Container(
                    width: _dotSize,
                    height: _dotSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: td.ac,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// The week card: the seven nights against the band strip over their
/// weekday labels.
class BreathingWeekCard extends StatelessWidget {
  const BreathingWeekCard({super.key, required this.controller});

  final BreathingController controller;

  static const double plotHeight = 76;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final bars = controller.bars;
    return BreathingCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          const BreathingCaptionRow(
            caption: BreathingCopy.weekCaption,
            value: '',
          ),
          SizedBox(
            height: plotHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final low = controller.bandLow;
                final high = controller.bandHigh;
                double yFor(double value) =>
                    plotHeight * (1 - value / BreathingController.axisMax);
                final bandTop = high == null
                    ? 0.0
                    : yFor(high.clamp(0, BreathingController.axisMax));
                final bandBottom = low == null
                    ? plotHeight
                    : yFor(low.clamp(0, BreathingController.axisMax));
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: bandTop,
                      child: Container(
                        height: (bandBottom - bandTop).clamp(0, plotHeight),
                        decoration: BoxDecoration(
                          color: td.well,
                          borderRadius: BorderRadius.circular(TdSize.rMd),
                        ),
                      ),
                    ),
                    for (var index = 0; index < bars.length; index++)
                      _nightDot(
                        context,
                        bars[index],
                        width,
                        index,
                        bars.length,
                        yFor,
                      ),
                  ],
                );
              },
            ),
          ),
          SizedBox(
            height: 14,
            child: Row(
              children: [
                for (final bar in bars)
                  Expanded(
                    child: Center(
                      child: Text(
                        BreathingCopy.weekdayLabel(bar.weekday),
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsCaption,
                          fontWeight: TdWeight.fwRegular,
                          color: td.mut,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _nightDot(
    BuildContext context,
    BreathingNightBar bar,
    double width,
    int index,
    int count,
    double Function(double) yFor,
  ) {
    final perHour = bar.perHour;
    double centerX(double w) => w * (index + 0.5) / count;
    if (perHour == null || count == 0) {
      return Positioned(
        left: centerX(width) - 6,
        top: plotHeight / 2 - 6,
        child: const TdDot(kind: DotKind.empty, size: 12),
      );
    }
    final td = context.td;
    final size = bar.isLatest ? 16.0 : 12.0;
    return Positioned(
      left: centerX(width) - size / 2,
      top: yFor(perHour) - size / 2,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: bar.isLatest ? td.ac : td.dg,
        ),
      ),
    );
  }
}

/// The failed page's status card: eleven dashes over `Nothing to show.`
class BreathingStatusCard extends StatelessWidget {
  const BreathingStatusCard({super.key});

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return BreathingCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
            BreathingCopy.nothingToShow,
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

/// The hand note under a row's cards, right aligned on the failed page.
class BreathingNoteRow extends StatelessWidget {
  const BreathingNoteRow(this.note, {super.key});

  final String note;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: Align(alignment: Alignment.centerRight, child: TdHandNote(note)),
    );
  }
}

Widget breathingBar(Color color, double width, double height) => Align(
  alignment: Alignment.centerLeft,
  child: Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(TdSize.rPill),
    ),
  ),
);
