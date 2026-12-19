// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/core/widgets/components/td_card.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/stress/controllers/stress_controller.dart';
import 'package:heliolytics/app/modules/stress/views/stress_copy.dart';

/// The Stress hero: the latest number, its verdict chip and the zone strip.
class StressHero extends StatelessWidget {
  const StressHero({super.key, required this.controller});

  final StressController controller;

  static const double _numberBoxHeight = 83;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final latestAt = controller.latestAt;
    final latest = controller.latestValue;
    final zone = controller.latestZone;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                StressCopy.caption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    latestAt == null
                        ? StressCopy.latest
                        : '${StressCopy.latest}${StressCopy.separator}'
                              '${formatChartTime(latestAt)}',
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwBold,
                      color: colors.mut,
                      letterSpacing: 1,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(
            height: _numberBoxHeight,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // The number gives way first: the pill stays full size and the
                // number scales down only when the row is too narrow for both.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      latest?.toString() ?? StressCopy.empty,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsNum92,
                        fontWeight: TdWeight.fwBold,
                        color: latest == null ? colors.dim : colors.ink,
                        letterSpacing: -5,
                        height: _numberBoxHeight / TdSize.fsNum92,
                        leadingDistribution: TextLeadingDistribution.even,
                      ),
                    ),
                  ),
                ),
                if (zone != null) _Verdict(zone: zone),
              ],
            ),
          ),
          _ZoneStrip(value: latest),
          _ZoneLabels(),
        ],
      ),
    );
  }
}

class _Verdict extends StatelessWidget {
  const _Verdict({required this.zone});

  final StressZone zone;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp10,
        TdSize.sp8,
        TdSize.sp14,
        TdSize.sp9,
      ),
      decoration: BoxDecoration(
        color: colors.ac,
        borderRadius: BorderRadius.circular(TdSize.rButton),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp5,
        children: [
          Icon(
            zone == StressZone.high ? TdIcons.flame : TdIcons.waves,
            size: 24,
            color: colors.onac,
          ),
          Text(
            StressCopy.verdict(zone),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsNum36,
              fontWeight: TdWeight.fwBold,
              color: colors.onac,
              letterSpacing: -1,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoneStrip extends StatelessWidget {
  const _ZoneStrip({required this.value});

  final int? value;

  static const double _barHeight = 16;
  static const double _stripHeight = 20;
  static const double _markerSize = 16;
  static const double _haloSize = 20;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: _stripHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final ratio = ((value ?? 0) / 100).clamp(0.0, 1.0);
          final markerLeft = (width * ratio - _markerSize / 2).clamp(
            0.0,
            width - _markerSize,
          );
          return Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: (_stripHeight - _barHeight) / 2,
                height: _barHeight,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: stressMediumMin.round(),
                        child: ColoredBox(color: colors.dl),
                      ),
                      Expanded(
                        flex: (stressHighMin - stressMediumMin).round(),
                        child: ColoredBox(color: colors.df),
                      ),
                      Expanded(
                        flex: (100 - stressHighMin).round(),
                        child: ColoredBox(color: colors.ink),
                      ),
                    ],
                  ),
                ),
              ),
              if (value != null) ...[
                Positioned(
                  left: markerLeft - (_haloSize - _markerSize) / 2,
                  top: 0,
                  width: _haloSize,
                  height: _haloSize,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.bg,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Positioned(
                  left: markerLeft,
                  top: (_stripHeight - _markerSize) / 2,
                  width: _markerSize,
                  height: _markerSize,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.ac,
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.bg),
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

class _ZoneLabels extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsTiny,
      fontWeight: TdWeight.fwRegular,
      color: colors.dim,
      height: 11 / TdSize.fsTiny,
    );
    return SizedBox(
      height: 12,
      child: LayoutBuilder(
        builder: (context, constraints) => Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              child: Text(StressCopy.zoneAxis[0], style: style),
            ),
            Positioned(
              left: constraints.maxWidth * stressMediumMin / 100,
              top: 0,
              child: FractionalTranslation(
                translation: const Offset(-0.5, 0),
                child: Text(StressCopy.zoneAxis[1], style: style),
              ),
            ),
            Positioned(
              left: constraints.maxWidth * stressHighMin / 100,
              top: 0,
              child: FractionalTranslation(
                translation: const Offset(-0.5, 0),
                child: Text(StressCopy.zoneAxis[2], style: style),
              ),
            ),
            Positioned(
              right: 0,
              top: 0,
              child: Text(StressCopy.zoneAxis[3], style: style),
            ),
          ],
        ),
      ),
    );
  }
}
