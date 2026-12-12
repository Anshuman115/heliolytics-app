// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

/// One faint ring of a setup hero.
class SetupRing {
  const SetupRing({
    required this.size,
    required this.opacity,
    required this.top,
  });

  final double size;
  final double opacity;
  final double top;
}

/// The circle art at the top of a setup body: the accent disc, its icon and
/// the rings or halo around it, at the Pen sizes.
class SetupHero extends StatelessWidget {
  const SetupHero({
    super.key,
    required this.height,
    required this.icon,
    required this.discTop,
    this.rings = const [],
    this.haloOpacity,
  });

  /// Permission: the three rings around the radar.
  static const List<SetupRing> radarRings = [
    SetupRing(size: 119, opacity: 0.22, top: 31),
    SetupRing(size: 151, opacity: 0.16, top: 15),
    SetupRing(size: 176, opacity: 0.1, top: 2),
  ];

  /// Find strap, scanning.
  static const List<SetupRing> scanRings = [
    SetupRing(size: 112, opacity: 0.22, top: 29),
    SetupRing(size: 143, opacity: 0.16, top: 14),
    SetupRing(size: 167, opacity: 0.1, top: 2),
  ];

  /// Find strap, nothing found: a tighter set of rings.
  static const List<SetupRing> narrowRings = [
    SetupRing(size: 99, opacity: 0.22, top: 26),
    SetupRing(size: 126, opacity: 0.16, top: 12),
    SetupRing(size: 147, opacity: 0.1, top: 2),
  ];

  /// Connect: the three rings around a 160 px hero.
  static const List<SetupRing> connectRings = [
    SetupRing(size: 106, opacity: 0.22, top: 27),
    SetupRing(size: 134, opacity: 0.16, top: 13),
    SetupRing(size: 157, opacity: 0.1, top: 2),
  ];

  final double height;
  final IconData icon;
  final double discTop;
  final List<SetupRing> rings;
  final double? haloOpacity;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget circle(double size, {Color? fill, Color? stroke, double? opacity}) =>
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: fill,
            border: stroke == null
                ? null
                : Border.all(color: stroke.withValues(alpha: opacity ?? 1)),
          ),
        );
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Stack(
        children: [
          for (final ring in rings)
            Positioned(
              left: (316 - ring.size) / 2,
              top: ring.top,
              child: circle(
                ring.size,
                stroke: colors.ac,
                opacity: ring.opacity,
              ),
            ),
          if (haloOpacity != null)
            Positioned(
              left: 112,
              top: discTop - 10,
              child: circle(104, stroke: colors.ac, opacity: haloOpacity),
            ),
          Positioned(
            left: 122,
            top: discTop,
            child: circle(84, fill: colors.card),
          ),
          Positioned(
            left: 146,
            top: discTop + 24,
            child: Icon(icon, size: 36, color: colors.acx),
          ),
        ],
      ),
    );
  }
}

/// The rounded status card: a dot and label with a value, then a caption.
class SetupStatusCard extends StatelessWidget {
  const SetupStatusCard({
    super.key,
    required this.label,
    required this.value,
    required this.caption,
    required this.active,
  });

  final String label;
  final String value;
  final String caption;

  /// The dot is accent when the state is good or in progress, dim otherwise.
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp16,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp8,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                spacing: TdSize.sp8,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: active ? colors.ac : colors.dim,
                    ),
                  ),
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBodyLg,
                      fontWeight: TdWeight.fwMedium,
                      height: 19 / TdSize.fsBodyLg,
                      color: colors.ink,
                    ),
                  ),
                ],
              ),
              Text(
                value,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwBold,
                  height: 18 / TdSize.fsBody,
                  color: colors.ink,
                ),
              ),
            ],
          ),
          Text(
            caption,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwRegular,
              height: 15 / TdSize.fsSm,
              color: colors.mut,
            ),
          ),
        ],
      ),
    );
  }
}

/// The accent problem banner: an icon tile beside a title over a caption.
class SetupBanner extends StatelessWidget {
  const SetupBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: colors.ac,
        borderRadius: BorderRadius.circular(TdSize.r22),
      ),
      child: Row(
        spacing: TdSize.sp12,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.onac,
              borderRadius: BorderRadius.circular(TdSize.rTile),
            ),
            child: Icon(icon, size: 22, color: colors.ac),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsTitleSm,
                    fontWeight: TdWeight.fwBold,
                    height: 20 / TdSize.fsTitleSm,
                    color: colors.onac,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    height: 15 / TdSize.fsSm,
                    color: colors.onac,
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

/// The handwritten line just above the CTA.
class SetupNote extends StatelessWidget {
  const SetupNote(
    this.text, {
    super.key,
    this.fontSize = TdSize.fsH3,
    this.lineHeight = 28,
  });

  final String text;
  final double fontSize;
  final double lineHeight;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontHand,
        fontSize: fontSize,
        fontWeight: TdWeight.fwSemibold,
        height: lineHeight / fontSize,
        color: colors.acx,
      ),
    );
  }
}

/// Loading bars in place of data the scan has not produced yet.
class SetupSkeleton extends StatelessWidget {
  const SetupSkeleton({super.key, this.bars = 3, this.lastBarWidth = 200});

  final int bars;
  final double lastBarWidth;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    BoxDecoration bar() => BoxDecoration(
      color: colors.well,
      borderRadius: BorderRadius.circular(TdSize.rPill),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [
        for (var i = 0; i < bars; i++)
          Container(
            width: i == bars - 1 ? lastBarWidth : double.infinity,
            height: 10,
            decoration: bar(),
          ),
      ],
    );
  }
}

/// The caption under a setup CTA button.
class SetupCaption extends StatelessWidget {
  const SetupCaption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsCaption,
        fontWeight: TdWeight.fwRegular,
        height: 14 / TdSize.fsCaption,
        color: colors.mut,
      ),
    );
  }
}

/// One muted 12 px line of a setup body.
class SetupLine extends StatelessWidget {
  const SetupLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsSm,
        fontWeight: TdWeight.fwRegular,
        height: 15 / TdSize.fsSm,
        color: colors.mut,
      ),
    );
  }
}

/// One figure over its label, as the three tiles of First sync and the data
/// dump draw them.
typedef SetupTileFigure = ({String value, String label});

/// A row of equal tiles, each a bold figure over a muted label.
class SetupTiles extends StatelessWidget {
  const SetupTiles(this.tiles, {super.key});

  final List<SetupTileFigure> tiles;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp8,
      children: [
        for (final tile in tiles)
          Expanded(
            child: Container(
              height: 62,
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: BorderRadius.circular(TdSize.rXl),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: TdSize.sp1,
                children: [
                  Text(
                    tile.value,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsH3,
                      fontWeight: TdWeight.fwBold,
                      letterSpacing: -0.6,
                      height: 28 / TdSize.fsH3,
                      color: colors.ink,
                    ),
                  ),
                  Text(
                    tile.label,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsXs,
                      fontWeight: TdWeight.fwRegular,
                      height: 13 / TdSize.fsXs,
                      color: colors.mut,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The card listing the four areas of data the strap holds, under a caps
/// caption.
class SetupAreasCard extends StatelessWidget {
  const SetupAreasCard(this.caption, {super.key});

  final String caption;

  static const _rows = [
    (icon: TdIcons.moon, label: 'Nights and sleep stages'),
    (icon: TdIcons.heartPulse, label: 'Heart rate, HRV and SpO2'),
    (icon: TdIcons.footprints, label: 'Workouts and steps'),
    (icon: TdIcons.waves, label: 'Stress and breathing'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp16,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp8,
        children: [
          Text(
            caption,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              letterSpacing: TdSize.lsCaps,
              height: 14 / TdSize.fsCaption,
              color: colors.mut,
            ),
          ),
          for (final row in _rows)
            Row(
              spacing: TdSize.sp6,
              children: [
                Icon(row.icon, size: TdSize.sp16, color: colors.acx),
                Text(
                  row.label,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    height: 15 / TdSize.fsSm,
                    color: colors.mut,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
