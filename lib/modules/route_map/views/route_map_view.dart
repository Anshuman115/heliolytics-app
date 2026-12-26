// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/route/route_geometry.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/route_map/controllers/route_map_controller.dart';
import 'package:heliolytics/modules/route_map/views/route_map_canvas.dart';
import 'package:heliolytics/modules/route_map/views/route_map_copy.dart';
import 'package:heliolytics/modules/route_map/views/route_map_gpx_sheet.dart';
import 'package:heliolytics/modules/route_map/views/route_map_splits.dart';

/// Workouts › Route map.
class RouteMapView extends GetView<RouteMapController> {
  const RouteMapView({super.key, this.tiles = true});

  /// False draws routes on a plain background, where no platform view exists.
  final bool tiles;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final colors = context.td;
      final drawn =
          state == RouteMapState.zones ||
          state == RouteMapState.splitHighlighted ||
          state == RouteMapState.gpxSheet ||
          state == RouteMapState.exportFailed;
      final page = Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            TdScreen(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp8,
                children: [
                  TdBackBar(
                    title: controller.title,
                    padding: EdgeInsets.zero,
                    actions: [
                      if (drawn)
                        TdPill(
                          label: RouteMapCopy.gpx,
                          icon: TdIcons.download,
                          tone: PillTone.well,
                          fillColor: colors.card,
                          onTap: () => unawaited(controller.openExport()),
                        ),
                    ],
                  ),
                  if (state == RouteMapState.loading)
                    const _Loading()
                  else if (state == RouteMapState.failed)
                    TdCard(
                      padding: const EdgeInsets.all(TdSize.sp18),
                      child: TdLoadFailed(
                        caption: RouteMapCopy.failedCaption,
                        title: RouteMapCopy.failedTitle,
                        message: RouteMapCopy.failedBody,
                        tryAgainLabel: RouteMapCopy.retry,
                        onTryAgain: () => unawaited(controller.load()),
                      ),
                    )
                  else if (state == RouteMapState.noGps)
                    const _NoRoute()
                  else if (controller.route.value!.splits.isEmpty)
                    Expanded(
                      child: _Route(
                        controller: controller,
                        tiles: tiles,
                        fill: true,
                      ),
                    )
                  else
                    _Route(controller: controller, tiles: tiles),
                ],
              ),
            ),
            TdModalLayer(
              label: RouteMapCopy.sheetTitle,
              onDismiss: controller.closeExport,
              child: state == RouteMapState.gpxSheet
                  ? RouteMapGpxSheet(controller: controller)
                  : null,
            ),
            if (state == RouteMapState.exportFailed)
              Positioned(
                left: TdSize.sp16,
                right: TdSize.sp16,
                bottom: TdSize.sp22,
                child: TdToast(
                  icon: TdIcons.triangleAlert,
                  label: RouteMapCopy.exportFailed,
                  action: TdPill(
                    label: RouteMapCopy.exportRetry,
                    fillColor: colors.bg,
                    labelColor: colors.ink,
                    onTap: () => unawaited(controller.openExport()),
                  ),
                ),
              ),
          ],
        ),
      );
      return TdSheetScope(
        open: state == RouteMapState.gpxSheet,
        onClose: controller.closeExport,
        child: page,
      );
    });
  }
}

class _Route extends StatefulWidget {
  const _Route({
    required this.controller,
    required this.tiles,
    this.fill = false,
  });

  final RouteMapController controller;
  final bool tiles;
  final bool fill;

  @override
  State<_Route> createState() => _RouteState();
}

class _RouteState extends State<_Route> {
  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Obx(() {
      final split = controller.selectedSplit;
      final map = RouteMapCanvas(
        drawing: _drawing(controller),
        tiles: widget.tiles,
        fill: widget.fill,
        callout: split == null
            ? null
            : RouteMapCopy.kmCallout(split.km, split.sec),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          if (widget.fill) Expanded(child: map) else map,
          RouteMapSplits(controller: controller),
        ],
      );
    });
  }

  Object? _key;
  late RouteDrawing _cached;

  /// Rebuilt only when the route or the chosen kilometre changes.
  RouteDrawing _drawing(RouteMapController controller) {
    final key = (controller.route.value, controller.selectedKm.value);
    if (key != _key) {
      _key = key;
      _cached = controller.drawing;
    }
    return _cached;
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        TdSkeleton(height: 390, radius: TdSize.rCard),
        TdSkeleton(height: 48, radius: TdSize.rXl),
        TdSkeleton(width: 150, height: 10),
      ],
    );
  }
}

class _NoRoute extends StatelessWidget {
  const _NoRoute();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    TextStyle text(double size, Color color, [FontWeight? weight]) => TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: size,
      fontWeight: weight ?? TdWeight.fwRegular,
      color: color,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        TdCard(
          padding: const EdgeInsets.symmetric(
            horizontal: TdSize.sp18,
            vertical: TdSize.sp64,
          ),
          child: Column(
            spacing: TdSize.sp10,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.ac,
                  borderRadius: BorderRadius.circular(TdSize.rTile),
                ),
                child: Icon(TdIcons.mapPinOff, size: 22, color: colors.onac),
              ),
              Text(
                RouteMapCopy.noRoute,
                style: text(TdSize.fsH3, colors.ink, TdWeight.fwBold),
              ),
              Text(
                RouteMapCopy.noRouteBody,
                textAlign: TextAlign.center,
                style: text(TdSize.fsLabel, colors.mut),
              ),
            ],
          ),
        ),
        Row(
          spacing: TdSize.sp8,
          children: [
            Icon(TdIcons.smartphone, size: 16, color: colors.acx),
            Expanded(
              child: Text(
                RouteMapCopy.strapNoGps,
                style: text(TdSize.fsLabel, colors.mut),
              ),
            ),
          ],
        ),
        TdButton(
          label: RouteMapCopy.back,
          icon: TdIcons.chevronLeft,
          kind: ButtonKind.secondary,
          onPressed: Get.back<void>,
        ),
      ],
    );
  }
}
