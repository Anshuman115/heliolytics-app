// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import 'package:heliolytics/core/route/route_geometry.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/route_painter.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/zone_color.dart';
import 'package:heliolytics/modules/route_map/views/route_map_copy.dart';

/// The route over OpenFreeMap tiles. Until the style loads, and for good when
/// it does not within [_loadLimit], the line is drawn on a plain background.
/// The tile server learns only which map area is viewed, never the points.
class RouteMapCanvas extends StatefulWidget {
  const RouteMapCanvas({
    super.key,
    required this.drawing,
    this.tiles = true,
    this.callout,
    this.fill = false,
  });

  final RouteDrawing drawing;

  /// False draws the plain background only, where no platform view exists.
  final bool tiles;

  /// The label over the highlighted kilometre.
  final String? callout;

  /// Takes the free height, never less than the usual map.
  final bool fill;

  @override
  State<RouteMapCanvas> createState() => _RouteMapCanvasState();
}

class _RouteMapCanvasState extends State<RouteMapCanvas> {
  static const Duration _loadLimit = Duration(seconds: 8);
  static const double _height = 390;
  static const String _line = 'route-line';
  static const String _points = 'route-points';
  static const EdgeInsets _inset = EdgeInsets.fromLTRB(36, 56, 36, 56);

  MapLibreMapController? _map;
  Timer? _timer;
  bool _loaded = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.tiles) {
      _timer = Timer(_loadLimit, () => setState(() => _failed = true));
    }
  }

  @override
  void didUpdateWidget(RouteMapCanvas old) {
    super.didUpdateWidget(old);
    if (_loaded && !identical(old.drawing, widget.drawing)) {
      unawaited(_update());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static String _hex(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  static List<double> _lngLat(GeoPoint point) => [point.lng, point.lat];

  Map<String, dynamic> _lineData(TdColors colors) => {
    'type': 'FeatureCollection',
    'features': [
      for (final run in widget.drawing.runs)
        if (run.points.length > 1)
          {
            'type': 'Feature',
            'properties': {
              'color': _hex(zoneColor(colors, run.zone)),
              'opacity': run.on ? 1.0 : 0.25,
            },
            'geometry': {
              'type': 'LineString',
              'coordinates': [for (final point in run.points) _lngLat(point)],
            },
          },
    ],
  };

  Map<String, dynamic> _pointData(TdColors colors) {
    Map<String, dynamic> feature(
      GeoPoint at,
      Color fill,
      double radius, [
      String label = '',
    ]) => {
      'type': 'Feature',
      'properties': {'color': _hex(fill), 'radius': radius, 'label': label},
      'geometry': {'type': 'Point', 'coordinates': _lngLat(at)},
    };
    final start = widget.drawing.start;
    final end = widget.drawing.end;
    return {
      'type': 'FeatureCollection',
      'features': [
        for (final mark in widget.drawing.marks)
          feature(mark.at, colors.ink, 9, '${mark.km}'),
        if (start != null) feature(start, colors.card, 6),
        if (end != null) feature(end, colors.ac, 6),
      ],
    };
  }

  Future<void> _onStyleLoaded() async {
    final map = _map;
    if (map == null || !mounted) return;
    _timer?.cancel();
    final colors = context.td;
    await map.addGeoJsonSource(_line, _lineData(colors));
    await map.addGeoJsonSource(_points, _pointData(colors));
    await map.addLineLayer(
      _line,
      'route-casing',
      LineLayerProperties(
        lineColor: _hex(colors.ink),
        lineOpacity: const ['get', 'opacity'],
        lineWidth: 7,
        lineCap: 'round',
        lineJoin: 'round',
      ),
    );
    await map.addLineLayer(
      _line,
      'route-zones',
      const LineLayerProperties(
        lineColor: ['get', 'color'],
        lineOpacity: ['get', 'opacity'],
        lineWidth: 4,
        lineCap: 'round',
        lineJoin: 'round',
      ),
    );
    await map.addCircleLayer(
      _points,
      'route-dots',
      CircleLayerProperties(
        circleRadius: const ['get', 'radius'],
        circleColor: const ['get', 'color'],
        circleStrokeColor: _hex(colors.ink),
        circleStrokeWidth: 2,
      ),
    );
    await map.addSymbolLayer(
      _points,
      'route-km',
      SymbolLayerProperties(
        textField: const ['get', 'label'],
        textFont: const ['Noto Sans Bold'],
        textSize: 10,
        textColor: _hex(colors.card),
        textAllowOverlap: true,
      ),
    );
    await _fit();
    if (mounted) {
      setState(() {
        _loaded = true;
        _failed = false;
      });
    }
  }

  Future<void> _update() async {
    final map = _map;
    if (map == null) return;
    final colors = context.td;
    await map.setGeoJsonSource(_line, _lineData(colors));
    await map.setGeoJsonSource(_points, _pointData(colors));
  }

  static LatLng _latLng(GeoPoint point) => LatLng(point.lat, point.lng);

  Future<void> _fit() async {
    final bounds = routeBounds(widget.drawing.all);
    await _map?.moveCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: _latLng(bounds.southWest),
          northeast: _latLng(bounds.northEast),
        ),
        left: _inset.left,
        top: _inset.top,
        right: _inset.right,
        bottom: _inset.bottom,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final plain = CustomPaint(
      painter: RoutePainter(
        drawing: widget.drawing,
        colors: colors,
        inset: _inset,
      ),
      child: const SizedBox.expand(),
    );
    final showMap = widget.tiles && !_failed;
    final callout = widget.callout;
    final map = ClipRRect(
          borderRadius: BorderRadius.circular(TdSize.rCard),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _height),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (showMap)
                  Positioned.fill(
                    child: MapLibreMap(
                      key: ValueKey(dark),
                      styleString:
                          'https://tiles.openfreemap.org/styles/'
                          '${dark ? 'dark' : 'positron'}',
                      initialCameraPosition: CameraPosition(
                        target: _latLng(
                          widget.drawing.start ?? (lat: 0, lng: 0),
                        ),
                        zoom: 14,
                      ),
                      compassEnabled: false,
                      // The line under the map carries the attribution.
                      attributionEnabled: false,
                      rotateGesturesEnabled: false,
                      tiltGesturesEnabled: false,
                      gestureRecognizers: const {
                        Factory<OneSequenceGestureRecognizer>(
                          EagerGestureRecognizer.new,
                        ),
                      },
                      onMapCreated: (map) {
                        _map = map;
                        _loaded = false;
                      },
                      onStyleLoadedCallback: () => unawaited(_onStyleLoaded()),
                    ),
                  ),
                if (!showMap || !_loaded) Positioned.fill(child: plain),
                if (showMap && _loaded)
                  Positioned(
                    right: TdSize.sp12,
                    top: TdSize.sp12,
                    child: TdIconButton(
                      icon: TdIcons.maximize2,
                      label: RouteMapCopy.fitRoute,
                      onPressed: () => unawaited(_fit()),
                    ),
                  ),
                if (callout != null)
                  Positioned(
                    left: TdSize.sp12,
                    right: 60,
                    top: TdSize.sp12,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: TdPill(label: callout, tone: PillTone.ink),
                      ),
                    ),
                  ),
                Positioned(
                  left: TdSize.sp12,
                  bottom: TdSize.sp12,
                  child: TdPill(
                    label: RouteMapCopy.phoneGps,
                    icon: TdIcons.smartphone,
                    tone: PillTone.well,
                    fillColor: colors.card,
                  ),
                ),
              ],
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp4,
      children: [
        if (widget.fill)
          Expanded(child: map)
        else
          SizedBox(height: _height, child: map),
        if (widget.tiles)
          Text(
            _failed ? RouteMapCopy.mapUnavailable : RouteMapCopy.attribution,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              color: colors.mut,
            ),
          ),
      ],
    );
  }
}
