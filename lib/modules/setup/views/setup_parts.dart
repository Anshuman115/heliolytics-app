// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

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
/// the rings or halo around it, at the OpenPencil sizes. Everything sits on the
/// horizontal centre of the body, whatever its width.
///
/// With [ripple] the rings grow out of the disc and fade, staggered, while the
/// scan runs. At rest, or with animations disabled, they are the static OpenPencil
/// rings.
class SetupHero extends StatefulWidget {
  const SetupHero({
    super.key,
    required this.height,
    required this.icon,
    required this.discTop,
    this.rings = const [],
    this.haloOpacity,
    this.ripple = false,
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

  /// The accent disc every hero draws.
  static const double discSize = 84;

  /// One ripple cycle.
  static const Duration rippleCycle = Duration(milliseconds: 1800);

  final double height;
  final IconData icon;
  final double discTop;
  final List<SetupRing> rings;
  final double? haloOpacity;

  /// Ripple the rings outward while true.
  final bool ripple;

  @override
  State<SetupHero> createState() => _SetupHeroState();
}

class _SetupHeroState extends State<SetupHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ripple = AnimationController(
    vsync: this,
    duration: SetupHero.rippleCycle,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncRipple();
  }

  @override
  void didUpdateWidget(SetupHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRipple();
  }

  void _syncRipple() {
    final animate =
        widget.ripple &&
        widget.rings.isNotEmpty &&
        !MediaQuery.disableAnimationsOf(context);
    if (animate) {
      if (!_ripple.isAnimating) unawaited(_ripple.repeat());
    } else if (_ripple.isAnimating || _ripple.value != 0) {
      _ripple.stop();
      _ripple.value = 0;
    }
  }

  @override
  void dispose() {
    _ripple.dispose();
    super.dispose();
  }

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
    final discTop = widget.discTop;
    final rings = widget.rings;
    return SizedBox(
      width: double.infinity,
      height: widget.height,
      child: Stack(
        children: [
          if (_ripple.isAnimating)
            AnimatedBuilder(
              animation: _ripple,
              builder: (context, _) {
                final centreY = discTop + SetupHero.discSize / 2;
                final reach = rings.last.size - SetupHero.discSize;
                return Stack(
                  children: [
                    for (var i = 0; i < rings.length; i++)
                      () {
                        final phase = (_ripple.value + i / rings.length) % 1;
                        final size =
                            SetupHero.discSize +
                            reach * _rippleCurve.transform(phase);
                        return setupHeroCentred(
                          centreY - size / 2,
                          circle(
                            size,
                            stroke: colors.ac,
                            opacity: rings.first.opacity * (1 - phase),
                          ),
                        );
                      }(),
                  ],
                );
              },
            )
          else
            for (final ring in rings)
              setupHeroCentred(
                ring.top,
                circle(ring.size, stroke: colors.ac, opacity: ring.opacity),
              ),
          if (widget.haloOpacity != null)
            setupHeroCentred(
              discTop - 10,
              circle(104, stroke: colors.ac, opacity: widget.haloOpacity),
            ),
          setupHeroCentred(discTop, circle(SetupHero.discSize, fill: colors.card)),
          setupHeroCentred(
            discTop + 24,
            Icon(widget.icon, size: 36, color: colors.acx),
          ),
        ],
      ),
    );
  }
}

/// A hero part centred on the body's horizontal centre, [top] from the hero's
/// top edge.
Widget setupHeroCentred(double top, Widget child) => Positioned(
  top: top,
  left: 0,
  right: 0,
  child: Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: child,
  ),
);

/// The strong ease-out the app uses for entrances.
const Curve _rippleCurve = Cubic(0.23, 1, 0.32, 1);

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
              // The value moves under the label when both do not fit.
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: TdSize.sp8,
                  children: [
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
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          for (final tile in tiles)
            Expanded(
              child: Container(
                constraints: const BoxConstraints(minHeight: 62),
                padding: const EdgeInsets.all(TdSize.sp4),
                decoration: BoxDecoration(
                  color: colors.well,
                  borderRadius: BorderRadius.circular(TdSize.rXl),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: TdSize.sp1,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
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
                    ),
                    Text(
                      tile.label,
                      textAlign: TextAlign.center,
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
      ),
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
                Expanded(
                  child: Text(
                    row.label,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwRegular,
                      height: 15 / TdSize.fsSm,
                      color: colors.mut,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
