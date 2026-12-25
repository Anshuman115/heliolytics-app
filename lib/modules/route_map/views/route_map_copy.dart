import 'package:intl/intl.dart';

import 'package:heliolytics/core/ist_time.dart';

abstract final class RouteMapCopy {
  static const String title = 'Route';
  static const String gpx = 'GPX';
  static const String phoneGps = 'Phone GPS';
  static const String phoneOnly = 'Phone only';
  static const String fitRoute = 'Fit route';
  static const String attribution =
      'OpenFreeMap \u00a9 OpenMapTiles, data from OpenStreetMap';
  static const String mapUnavailable =
      'Map didn\u2019t load. Showing your route only.';
  static const String tapKm = 'Tap a km to show it.';
  static const String tapAgain = 'Tap it again for the whole route.';
  static const String noRoute = 'No route';
  static const String noRouteBody = 'Indoors, or no phone GPS.';
  static const String strapNoGps = 'The strap has no GPS.';
  static const String back = 'Back to summary';
  static const String failedCaption = 'ROUTE';
  static const String failedTitle = 'Not loaded';
  static const String failedBody = 'Route didn\u2019t load.';
  static const String retry = 'Try again';
  static const String sheetCaption = 'EXPORT ROUTE';
  static const String sheetTitle = 'Share as GPX';
  static const String close = 'Close';
  static const String preparing = 'Preparing the file';
  static const String sheetNote = 'Phone GPS points only.';
  static const String share = 'Share file';
  static const String exportFailed = 'Couldn\u2019t write the file';
  static const String exportRetry = 'Retry';

  static String km(int km) => 'KM $km';

  static String kmCallout(int km, int sec) => 'Km $km \u00b7 ${clock(sec)}';

  static String kmTime(int km, int sec) => 'Km $km in ${clock(sec)}';

  static String kmStats(int? bpm, int? zone) => [
    if (bpm != null) '$bpm bpm',
    if (zone != null) 'Zone $zone',
  ].join(' \u00b7 ');

  static String clock(int sec) =>
      '${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')}';

  static String titled(String what) => '$title \u00b7 $what';

  static final DateFormat _day = DateFormat('d MMM');

  /// `Run · 30 Nov.gpx`, with no character a file name cannot hold.
  static String fileName(String sport, DateTime? startedAt) {
    final name = [
      sport.isEmpty ? title : sport,
      if (startedAt != null) _day.format(istWallClock(startedAt)),
    ].join(' \u00b7 ');
    return '${name.replaceAll(RegExp(r'[/\\:*?"<>|]'), '-')}.gpx';
  }

  static String fileSize(int bytes, String distance) =>
      '${(bytes / 1024).ceil()} KB \u00b7 $distance';
}
