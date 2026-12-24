// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_copy.dart';

/// The small route card above the controls, with a hand-drawn map preview.
class LiveDistanceMapHint extends StatelessWidget {
  const LiveDistanceMapHint({super.key, required this.controller});

  final LiveDistanceController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final weak = controller.state == LiveDistanceState.gpsWeak;
    final title = weak ? LiveDistanceCopy.routeGap : LiveDistanceCopy.route;
    final label = switch (controller.state) {
      LiveDistanceState.gpsWeak => LiveDistanceCopy.phoneLostSky,
      LiveDistanceState.offline => LiveDistanceCopy.mapTilesOffline,
      _ when controller.locationOff => LiveDistanceCopy.locationOffTitle,
      _ => LiveDistanceCopy.gpsFromPhone,
    };
    return TdTap(
      onTap: controller.toggleMap,
      child: TdCard(
        height: 80,
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp14,
          vertical: TdSize.sp12,
        ),
        child: Row(
          spacing: TdSize.sp14,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(TdSize.rTile),
              child: SizedBox(
                width: 84,
                height: 56,
                child: CustomPaint(
                  painter: LiveRoutePainter(
                    points: controller.track,
                    well: colors.well,
                    street: colors.card,
                    route: weak ? colors.dim : colors.acx,
                    dot: colors.ac,
                    dotEdge: colors.ink,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp4,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBodyLg,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      height: 19 / TdSize.fsBodyLg,
                    ),
                  ),
                  Row(
                    spacing: TdSize.sp6,
                    children: [
                      Icon(TdIcons.smartphone, size: 16, color: colors.acx),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsLabel,
                            fontWeight: TdWeight.fwRegular,
                            color: colors.mut,
                            height: 17 / TdSize.fsLabel,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(TdIcons.chevronRight, size: 18, color: colors.mut),
          ],
        ),
      ),
    );
  }
}

/// The expanded map: the route over a full card, with the zone and the
/// distance and time panel.
class LiveDistanceMapCard extends StatelessWidget {
  const LiveDistanceMapCard({super.key, required this.controller});

  final LiveDistanceController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final liveBpm = controller.liveBpm;
    final zone = liveBpm == null
        ? null
        : LiveDistanceCopy.zoneChip(liveBpm, controller.zone);
    return ClipRRect(
      borderRadius: BorderRadius.circular(TdSize.rCard),
      child: SizedBox(
        height: 330,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: LiveRoutePainter(
                  points: controller.track,
                  well: colors.well,
                  street: colors.card,
                  route: colors.acx,
                  dot: colors.ac,
                  dotEdge: colors.ink,
                  mapSize: true,
                ),
              ),
            ),
            Positioned(
              left: TdSize.sp12,
              right: TdSize.sp12,
              top: TdSize.sp12,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (zone != null)
                    TdPill(
                      label: zone,
                      icon: TdIcons.heart,
                      tone: PillTone.accent,
                    ),
                  TdPill(
                    label: LiveDistanceCopy.routeOnly,
                    icon: TdIcons.route,
                    tone: PillTone.well,
                    fillColor: colors.card,
                    onTap: controller.toggleMap,
                  ),
                ],
              ),
            ),
            Positioned(
              left: TdSize.sp12,
              right: TdSize.sp12,
              bottom: TdSize.sp11,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _MapPanel(controller: controller),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapPanel extends StatelessWidget {
  const _MapPanel({required this.controller});

  final LiveDistanceController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final approximate = controller.distanceApproximate;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp14,
        vertical: TdSize.sp10,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rButton),
      ),
      child: Row(
        spacing: TdSize.sp14,
        children: [
          _PanelValue(
            label: LiveDistanceCopy.kmLabel,
            value: _km(controller.distanceM),
            faded: approximate,
          ),
          _PanelValue(
            label: LiveDistanceCopy.timeLabel,
            value: LiveDistanceCopy.clock(controller.elapsedSec),
            faded: false,
          ),
        ],
      ),
    );
  }
}

String _km(int? metres) {
  if (metres == null) return LiveDistanceCopy.empty;
  return distanceInChosenUnit(metres / 1000).toStringAsFixed(2);
}

class _PanelValue extends StatelessWidget {
  const _PanelValue({
    required this.label,
    required this.value,
    required this.faded,
  });

  final String label;
  final String value;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwRegular,
            color: colors.mut,
            height: 14 / TdSize.fsCaption,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsTitle,
            fontWeight: TdWeight.fwBold,
            color: faded ? colors.dim : colors.ink,
            height: 22 / TdSize.fsTitle,
          ),
        ),
      ],
    );
  }
}

/// The two dots under the expanded map: hint view and map view.
class LiveDistanceViewDots extends StatelessWidget {
  const LiveDistanceViewDots({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp6,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [_dot(colors.dl), _dot(colors.ink)],
    );
  }

  Widget _dot(Color color) => Container(
    width: 7,
    height: 7,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// Draws the fixture track as a route over four quiet streets.
class LiveRoutePainter extends CustomPainter {
  const LiveRoutePainter({
    required this.points,
    required this.well,
    required this.street,
    required this.route,
    required this.dot,
    required this.dotEdge,
    this.mapSize = false,
  });

  final List<WorkoutTrackPoint> points;
  final Color well;
  final Color street;
  final Color route;
  final Color dot;
  final Color dotEdge;

  /// True for the full map card, which pads the route further from the edge.
  final bool mapSize;

  static const EdgeInsets _hintInset = EdgeInsets.all(5);

  /// Keeps the route clear of the chips above it and the panel below it.
  static const EdgeInsets _mapInset = EdgeInsets.fromLTRB(26, 58, 26, 80);

  static const double _metresPerDegree = 111320;

  /// The least ground the drawing covers, so GPS drift while standing still
  /// does not fill the map.
  static const double _minSpanM = 50;

  /// Fits [points] into [area] with north up and one scale both ways, so the
  /// route keeps its real shape.
  static List<Offset> project(List<WorkoutTrackPoint> points, Rect area) {
    final lats = points.map((point) => point.lat);
    final lngs = points.map((point) => point.lng);
    final midLat = (lats.reduce(math.min) + lats.reduce(math.max)) / 2;
    final midLng = (lngs.reduce(math.min) + lngs.reduce(math.max)) / 2;
    final lngMetres = _metresPerDegree * math.cos(midLat * math.pi / 180);
    final spanX = (lngs.reduce(math.max) - lngs.reduce(math.min)) * lngMetres;
    final spanY =
        (lats.reduce(math.max) - lats.reduce(math.min)) * _metresPerDegree;
    final scale = math.min(
      area.width / math.max(spanX, _minSpanM),
      area.height / math.max(spanY, _minSpanM),
    );
    return [
      for (final point in points)
        area.center +
            Offset(
              (point.lng - midLng) * lngMetres * scale,
              (midLat - point.lat) * _metresPerDegree * scale,
            ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = well);
    final streetPaint = Paint()
      ..color = street
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (var index = 0; index < 4; index++) {
      final y = size.height * (0.18 + index * 0.21);
      final path = Path()
        ..moveTo(-4, y + size.height * 0.08)
        ..quadraticBezierTo(
          size.width * 0.45,
          y - size.height * 0.05,
          size.width + 4,
          y + size.height * 0.06,
        );
      canvas.drawPath(path, streetPaint);
    }
    if (points.isEmpty) return;

    final offsets = project(points, (mapSize ? _mapInset : _hintInset)
        .deflateRect(Offset.zero & size));

    final routePaint = Paint()
      ..color = route
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (final offset in offsets.skip(1)) {
      path.lineTo(offset.dx, offset.dy);
    }
    canvas.drawPath(path, routePaint);

    final here = offsets.last;
    final radius = mapSize ? 8.0 : 4.0;
    canvas.drawCircle(here, radius, Paint()..color = dot);
    canvas.drawCircle(
      here,
      radius,
      Paint()
        ..color = dotEdge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant LiveRoutePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.well != well ||
      oldDelegate.street != street ||
      oldDelegate.route != route ||
      oldDelegate.dot != dot ||
      oldDelegate.dotEdge != dotEdge ||
      oldDelegate.mapSize != mapSize;
}
