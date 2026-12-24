// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/core/utils/max_hr_source_copy.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/modules/hr_zones/views/hr_zones_copy.dart';

/// The MAX HEART RATE hero card: the big number, its source chip and the
/// Set max / Learn it again actions.
class HrZonesHeroCard extends StatelessWidget {
  const HrZonesHeroCard({
    super.key,
    required this.profile,
    required this.onSetMax,
    required this.onLearnAgain,
    this.learning = false,
  });

  final HrZoneProfile profile;
  final VoidCallback onSetMax;
  final VoidCallback onLearnAgain;

  /// True while the server learns the maximum again.
  final bool learning;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (sourceLabel, sourceIcon) = MaxHrSourceCopy.chip(profile.source);
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                HrZonesCopy.maxHrCaption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  letterSpacing: TdSize.lsCaps,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              SizedBox(
                height: TdSize.fsHero,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: TdSize.sp4,
                  children: [
                    Text(
                      '${profile.maxHr}',
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsHero,
                        fontWeight: TdWeight.fwBold,
                        letterSpacing: -2.5,
                        color: colors.ink,
                        height: 1,
                      ),
                    ),
                    Text(
                      HrZonesCopy.bpm,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwRegular,
                        color: colors.mut,
                        height: 15 / TdSize.fsSm,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(
            height: 27,
            child: Row(
              spacing: TdSize.sp6,
              children: [
                TdPill(
                  label: sourceLabel,
                  icon: sourceIcon,
                  tone: PillTone.accent,
                ),
                const Spacer(),
              ],
            ),
          ),
          SizedBox(
            height: 27,
            child: Row(
              spacing: TdSize.sp6,
              children: [
                TdPill(
                  label: HrZonesCopy.setMax,
                  icon: TdIcons.pencil,
                  tone: PillTone.ink,
                  fillColor: colors.ink,
                  labelColor: colors.bg,
                  onTap: learning ? null : onSetMax,
                ),
                TdPill(
                  label: learning
                      ? HrZonesCopy.learning
                      : HrZonesCopy.learnAgain,
                  icon: learning ? TdIcons.loader : TdIcons.refreshCw,
                  tone: PillTone.well,
                  onTap: learning ? null : onLearnAgain,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The ZONES card: the edge scale and the five zone rows.
class HrZonesZonesCard extends StatelessWidget {
  const HrZonesZonesCard({
    super.key,
    required this.model,
    required this.startsPct,
    required this.custom,
    required this.openZone,
    required this.onZoneTap,
  });

  final HrZoneModel model;
  final List<double> startsPct;
  final bool custom;
  final int? openZone;
  final ValueChanged<int> onZoneTap;

  List<int> get _startsBpm => [
    for (var zone = 1; zone <= 5; zone++) model.startBpm(zone),
  ];

  bool _changedBoundary(int index) =>
      custom && startsPct[index] != defaultZoneStartsPct[index];

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final starts = _startsBpm;
    final changed = [for (var i = 0; i < 5; i++) _changedBoundary(i)];
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          SizedBox(
            height: 21,
            child: Row(
              spacing: TdSize.sp8,
              children: [
                Text(
                  HrZonesCopy.zonesCaption,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwMedium,
                    letterSpacing: TdSize.lsCaps,
                    color: colors.mut,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
                const Spacer(),
                if (custom)
                  const _CustomChip()
                else
                  Text(
                    HrZonesCopy.tapToMoveEdges,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsXs,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                      height: 13 / TdSize.fsXs,
                    ),
                  ),
              ],
            ),
          ),
          HrZonesScale(model: model, changed: changed),
          for (var zone = 1; zone <= 5; zone++)
            HrZonesZoneRow(
              zone: zone,
              startBpm: starts[zone - 1],
              endBpm: zone < 5 ? starts[zone] - 1 : null,
              highlighted: changed[zone - 1] || (zone < 5 && changed[zone]),
              open: openZone == zone,
              onTap: () => onZoneTap(zone),
            ),
        ],
      ),
    );
  }
}

class _CustomChip extends StatelessWidget {
  const _CustomChip();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 21,
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp10,
        vertical: TdSize.sp3,
      ),
      decoration: BoxDecoration(
        color: colors.ac,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Row(
        spacing: TdSize.sp5,
        children: [
          Icon(TdIcons.slidersHorizontal, size: 13, color: colors.onac),
          Text(
            HrZonesCopy.custom,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwBold,
              color: colors.onac,
              height: 15 / TdSize.fsSm,
            ),
          ),
        ],
      ),
    );
  }
}

/// The zone scale: five coloured segments and the six bpm edge labels.
class HrZonesScale extends StatelessWidget {
  const HrZonesScale({super.key, required this.model, required this.changed});

  final HrZoneModel model;
  final List<bool> changed;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final starts = [
      for (var zone = 1; zone <= 5; zone++) model.startBpm(zone),
    ];
    final points = [...starts, model.maxHr];
    final segmentColors = [
      colors.dl,
      colors.dim,
      colors.mut,
      colors.dg,
      colors.ac,
    ];
    final first = points.first.toDouble();
    final span = math.max(1.0, points.last - first);

    double position(int bpm) => ((bpm - first) / span).clamp(0.0, 1.0);

    return SizedBox(
      height: 34,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          const labelWidth = 30.0;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(TdSize.rPill),
                child: SizedBox(
                  height: 14,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < 5; i++)
                        Expanded(
                          flex: math.max(
                            1,
                            ((position(points[i + 1]) - position(points[i])) *
                                    10000)
                                .round(),
                          ),
                          child: ColoredBox(color: segmentColors[i]),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: TdSize.sp6),
              SizedBox(
                height: 14,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var i = 0; i < points.length; i++)
                      Positioned(
                        left: (position(points[i]) * width - labelWidth / 2)
                            .clamp(0.0, math.max(0.0, width - labelWidth)),
                        child: SizedBox(
                          width: labelWidth,
                          child: Text(
                            '${points[i]}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsXs,
                              fontWeight: i < 5 && changed[i]
                                  ? TdWeight.fwBold
                                  : TdWeight.fwRegular,
                              color: i < 5 && changed[i]
                                  ? colors.acx
                                  : colors.mut,
                              height: 13 / TdSize.fsXs,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One zone row: colour key, zone number and name, bpm range and chevron.
class HrZonesZoneRow extends StatelessWidget {
  const HrZonesZoneRow({
    super.key,
    required this.zone,
    required this.startBpm,
    required this.endBpm,
    required this.highlighted,
    required this.open,
    required this.onTap,
  });

  final int zone;
  final int startBpm;
  final int? endBpm;
  final bool highlighted;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final keyColor = switch (zone) {
      1 => colors.dl,
      2 => colors.dim,
      3 => colors.mut,
      4 => colors.dg,
      _ => colors.ac,
    };
    final range = endBpm == null ? '$startBpm+' : '$startBpm\u2013$endBpm';
    return TdTap(
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp7,
          horizontal: TdSize.sp8,
        ),
        decoration: BoxDecoration(
          color: open ? colors.well : null,
          borderRadius: BorderRadius.circular(TdSize.rXl),
        ),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Container(
              width: 6,
              height: 34,
              decoration: BoxDecoration(
                color: keyColor,
                borderRadius: BorderRadius.circular(TdSize.rBarLg),
              ),
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    HrZonesCopy.zoneCaption(zone),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsXs,
                      fontWeight: TdWeight.fwMedium,
                      letterSpacing: TdSize.lsCaps,
                      color: colors.mut,
                      height: 13 / TdSize.fsXs,
                    ),
                  ),
                  Text(
                    HrZonesCopy.zoneName(zone),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBodyLg,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      height: 19 / TdSize.fsBodyLg,
                    ),
                  ),
                ],
              ),
            ),
            Row(
              spacing: TdSize.sp4,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  range,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsTitle,
                    fontWeight: TdWeight.fwBold,
                    color: highlighted ? colors.acx : colors.ink,
                    height: 22 / TdSize.fsTitle,
                  ),
                ),
                Text(
                  HrZonesCopy.bpm,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsXs,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 13 / TdSize.fsXs,
                  ),
                ),
              ],
            ),
            Icon(TdIcons.chevronRight, size: 16, color: colors.mut),
          ],
        ),
      ),
    );
  }
}
