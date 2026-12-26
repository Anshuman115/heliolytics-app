// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/route/route_geometry.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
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
                    pauses: controller.pauses,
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
                  pauses: controller.pauses,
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
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: TdSize.sp8,
                runSpacing: TdSize.sp8,
                children: [
                  if (zone != null)
                    DefaultTextStyle.merge(
                      style: const TextStyle(fontFeatures: tdTabularFigures),
                      child: TdPill(
                        label: zone,
                        icon: TdIcons.heart,
                        tone: PillTone.accent,
                      ),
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
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: _MapPanel(controller: controller),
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
            value: _km(
              controller.distanceM,
              approximate: controller.distanceApproximate,
            ),
          ),
          // Without a pace the hero above already shows the time.
          if (controller.noPace)
            const _PanelValue(label: LiveDistanceCopy.noPace, value: null)
          else
            _PanelValue(
              label: LiveDistanceCopy.timeLabel,
              value: LiveDistanceCopy.clock(controller.elapsedSec),
              ticks: true,
            ),
        ],
      ),
    );
  }
}

String _km(int? metres, {required bool approximate}) {
  if (metres == null) return LiveDistanceCopy.empty;
  final distance = distanceInChosenUnit(metres / 1000);
  return approximate
      ? '${LiveDistanceCopy.approx} ${distance.toStringAsFixed(1)}'
      : distance.toStringAsFixed(2);
}

class _PanelValue extends StatelessWidget {
  const _PanelValue({
    required this.label,
    required this.value,
    this.ticks = false,
  });

  final String label;

  /// Null for a value that is missing.
  final String? value;

  /// True for a running clock, whose digits keep one width.
  final bool ticks;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return MergeSemantics(
      child: Column(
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
            value ?? LiveDistanceCopy.empty,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsTitle,
              fontWeight: TdWeight.fwBold,
              fontFeatures: ticks ? tdTabularFigures : null,
              color: value == null ? colors.mut : colors.ink,
              height: 22 / TdSize.fsTitle,
            ),
          ),
        ],
      ),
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
    this.pauses = const [],
    this.mapSize = false,
  });

  final List<WorkoutTrackPoint> points;

  /// No line joins the points either side of a pause.
  final List<WorkoutPause> pauses;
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

  /// Fits [points] into [area] with north up and one scale both ways, so the
  /// route keeps its real shape. The least ground covered is 50 m, so GPS
  /// drift while standing still does not fill the map.
  static List<Offset> project(List<WorkoutTrackPoint> points, Rect area) {
    final projection = RouteProjection(
      points.map((point) => (lat: point.lat, lng: point.lng)),
      area,
    );
    return [
      for (final point in points)
        projection((lat: point.lat, lng: point.lng)),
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
    var pause = 0;
    for (var index = 1; index < offsets.length; index++) {
      var paused = false;
      while (pause < pauses.length &&
          pauses[pause].startedAt.isBefore(points[index].at)) {
        paused |= !pauses[pause].startedAt.isBefore(points[index - 1].at);
        pause++;
      }
      final offset = offsets[index];
      paused
          ? path.moveTo(offset.dx, offset.dy)
          : path.lineTo(offset.dx, offset.dy);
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
      oldDelegate.pauses != pauses ||
      oldDelegate.well != well ||
      oldDelegate.street != street ||
      oldDelegate.route != route ||
      oldDelegate.dot != dot ||
      oldDelegate.dotEdge != dotEdge ||
      oldDelegate.mapSize != mapSize;
}
