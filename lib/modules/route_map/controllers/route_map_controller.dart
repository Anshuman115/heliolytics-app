import 'dart:async';
import 'dart:io';

import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/route/route_geometry.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/data/models/activity_detail.dart';
import 'package:heliolytics/data/models/activity_route.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/modules/route_map/views/route_map_copy.dart';

/// The Route map states OpenPencil draws.
enum RouteMapState {
  loading,
  failed,
  noGps,
  zones,
  splitHighlighted,
  gpxSheet,
  exportFailed,
}

/// Workouts › Route map: one workout's recorded route, its splits and its GPX
/// export.
class RouteMapController extends GetxController {
  RouteMapController({
    required this.id,
    required ActivitiesService activities,
    Future<ShareResult> Function(ShareParams)? share,
    Future<Directory> Function()? temporaryDirectory,
  }) : _activities = activities,
       _share = share ?? SharePlus.instance.share,
       _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory;

  final String id;
  final ActivitiesService _activities;
  final Future<ShareResult> Function(ShareParams) _share;
  final Future<Directory> Function() _temporaryDirectory;

  final status = LoadStatus.loading.obs;
  final route = Rxn<ActivityRoute>();
  final detail = Rxn<ActivityDetail>();
  final selectedKm = RxnInt();
  final sheetOpen = false.obs;
  final exportFailed = false.obs;

  /// The GPX file the open sheet shares, and its size; null while it is made.
  final gpxFile = Rxn<({File file, int bytes})>();

  List<double> _distances = const [];
  int _export = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  RouteMapState get state {
    if (status.value == LoadStatus.loading) return RouteMapState.loading;
    if (status.value == LoadStatus.failed) return RouteMapState.failed;
    if (route.value == null) return RouteMapState.noGps;
    if (sheetOpen.value) return RouteMapState.gpxSheet;
    if (exportFailed.value) return RouteMapState.exportFailed;
    if (selectedKm.value != null) return RouteMapState.splitHighlighted;
    return RouteMapState.zones;
  }

  Future<void> load() async {
    status.value = LoadStatus.loading;
    final detailRead = _readDetail();
    try {
      final read = await _activities.fetchRoute(id);
      await detailRead;
      if (isClosed) return;
      _distances = read == null ? const [] : routeDistances(read.points);
      selectedKm.value = null;
      route.value = read == null || read.points.isEmpty ? null : read;
      status.value = LoadStatus.ready;
    } catch (error) {
      AppLogger.instance.log('Route read failed', tag: 'workouts', error: error);
      if (!isClosed) status.value = LoadStatus.failed;
    }
  }

  /// The workout only names the page and the file, so a failed read of it
  /// leaves both plain.
  Future<void> _readDetail() async {
    try {
      final read = await _activities.fetchDetail(id);
      if (!isClosed) detail.value = read;
    } catch (error) {
      AppLogger.instance.log(
        'Route workout read failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  double get totalMetres =>
      detail.value?.distanceM?.toDouble() ??
      (_distances.isEmpty ? 0 : _distances.last);

  String get distanceText =>
      '${displayDistanceText(totalMetres)} ${distanceUnitLabel()}';

  static String displayDistanceText(double metres) =>
      distanceInChosenUnit(metres / 1000).toStringAsFixed(1);

  String get title => switch (state) {
    RouteMapState.loading || RouteMapState.failed => RouteMapCopy.title,
    RouteMapState.noGps => detail.value == null
        ? RouteMapCopy.title
        : RouteMapCopy.titled(detail.value!.title),
    _ => RouteMapCopy.titled(distanceText),
  };

  /// The line the page draws, with only the selected kilometre lit.
  RouteDrawing get drawing => RouteDrawing.from(
    route.value?.points ?? const [],
    km: selectedKm.value,
    distances: _distances,
  );

  RouteSplit? get selectedSplit {
    final km = selectedKm.value;
    return route.value?.splits.firstWhereOrNull((split) => split.km == km);
  }

  int? get selectedZone {
    final km = selectedKm.value;
    final points = route.value?.points;
    if (km == null || points == null) return null;
    return zoneOfKm(points, _distances, km);
  }

  /// Shows kilometre [km]; a second tap shows the whole route again.
  void toggleKm(int km) =>
      selectedKm.value = selectedKm.value == km ? null : km;

  String get fileName => RouteMapCopy.fileName(
    detail.value?.title ?? '',
    detail.value?.startedAt ?? route.value?.points.first.ts,
  );

  /// Opens the GPX sheet and writes the file it will share.
  Future<void> openExport() async {
    final attempt = ++_export;
    exportFailed.value = false;
    gpxFile.value = null;
    sheetOpen.value = true;
    try {
      final gpx = await _activities.fetchRouteGpx(id);
      final directory = await _temporaryDirectory();
      final file = File('${directory.path}/$fileName');
      await file.writeAsString(gpx);
      final bytes = await file.length();
      if (attempt == _export && sheetOpen.value) {
        gpxFile.value = (file: file, bytes: bytes);
      }
    } catch (error) {
      if (attempt == _export && sheetOpen.value) _fail(error);
    }
  }

  void closeExport() => sheetOpen.value = false;

  /// Hands the file to the share sheet. Cancelling there changes nothing.
  Future<void> share() async {
    final ready = gpxFile.value;
    if (ready == null) return;
    sheetOpen.value = false;
    try {
      await _share(
        ShareParams(
          files: [XFile(ready.file.path, mimeType: 'application/gpx+xml')],
        ),
      );
    } catch (error) {
      _fail(error);
    }
  }

  void _fail(Object error) {
    AppLogger.instance.log('GPX export failed', tag: 'workouts', error: error);
    if (isClosed) return;
    sheetOpen.value = false;
    exportFailed.value = true;
  }
}
