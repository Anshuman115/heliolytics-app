import 'dart:async';

import 'package:dio/dio.dart';

import 'package:heliolytics/data/models/activity_detail.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/activity_route.dart';
import 'package:heliolytics/data/models/personal_best.dart';
import 'package:heliolytics/data/models/workout_suggestion.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/api_path.dart';
import 'package:heliolytics/data/services/api/api_service.dart';
import 'package:heliolytics/data/services/api/fixture_store.dart';

/// Activities from `GET /api/activities`, one workout's detail from
/// `GET /api/activities/{id}`, and the workout edits, suggestions and
/// soft-delete calls the Edit workout screens make.
class ActivitiesService extends ApiService {
  ActivitiesService(super.server, {super.dio, super.policy});

  static const String suggestionsPath = '/api/workout-suggestions';

  static String activityPath(String id) =>
      '/api/activities/${ApiPath.segment(id)}';

  final StreamController<String> _changes =
      StreamController<String>.broadcast();

  /// The days whose workouts changed: one event per workout write that landed,
  /// so open pages can read that day again.
  Stream<String> get changes => _changes.stream;

  /// Reports a change on [dayKey] for writes whose answer does not carry it.
  void markChanged(String dayKey) {
    if (_changes.isClosed) return;
    _changes.add(dayKey);
  }

  @override
  void onClose() {
    unawaited(_changes.close());
    super.onClose();
  }

  Future<List<ActivityMetric>> fetchDay(String dayKey) =>
      fetchRange(dayKey, dayKey);

  /// Activities whose day is in the inclusive range [fromKey] to [toKey],
  /// optionally narrowed to one sport.
  Future<List<ActivityMetric>> fetchRange(
    String fromKey,
    String toKey, {
    String? sport,
    int? sportType,
  }) async {
    const path = '/api/activities';
    final data = await getJsonObject(
      path,
      query: {
        'from': fromKey,
        'to': toKey,
        if (sport != null) 'sport': sport,
        if (sportType != null) 'sportType': '$sportType',
      },
    );
    return parseModel(path, () {
      final activities = requireList(data, 'activities', path);
      return activities
          .map(
            (e) => ActivityMetric.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
    });
  }

  /// The all-time bests the server has; kinds it has none of are left out.
  Future<List<PersonalBest>> fetchBests() async {
    const path = '/api/bests';
    final data = await getJsonObject(path);
    return parseModel(path, () {
      final kinds = BestKind.values.asNameMap();
      return PersonalBests.fromJson({
        'bests': [
          for (final best in requireList(data, 'bests', path))
            if (kinds.containsKey((best as Map)['kind'])) best,
        ],
      }).bests;
    });
  }

  /// One workout's detail.
  Future<ActivityDetail> fetchDetail(String id) async {
    final path = activityPath(id);
    final data = await getJsonObject(path);
    return parseModel(path, () => ActivityDetail.fromJson(data));
  }

  /// The recorded route of one workout; null when the workout has none (404).
  Future<ActivityRoute?> fetchRoute(String id) async {
    final path = '${activityPath(id)}/route';
    try {
      final data = await getJsonObject(path);
      return await parseModel(path, () => ActivityRoute.fromJson(data));
    } on ApiException catch (error) {
      if (error.type == ApiFailureType.notFound) return null;
      rethrow;
    } on FixtureMissingError {
      return null;
    }
  }

  /// The route as a GPX 1.1 document.
  Future<String> fetchRouteGpx(String id) async {
    if (!demo) return await getText('${activityPath(id)}/route.gpx');
    final route = await fetchRoute(id);
    if (route == null) {
      throw const ApiException(type: ApiFailureType.notFound, path: 'demo');
    }
    return _demoGpx(route);
  }

  static String _demoGpx(ActivityRoute route) {
    final segments = <int, StringBuffer>{};
    for (final point in route.points) {
      (segments[point.segment] ??= StringBuffer()).write(
        '<trkpt lat="${point.lat}" lon="${point.lng}">'
        '<time>${point.ts.toIso8601String()}</time></trkpt>',
      );
    }
    return '<?xml version="1.0" encoding="UTF-8"?>'
        '<gpx version="1.1" creator="Heliolytics" '
        'xmlns="http://www.topografix.com/GPX/1/1"><trk>'
        '${segments.values.map((s) => '<trkseg>$s</trkseg>').join()}'
        '</trk></gpx>';
  }

  /// Trims a recorded workout to [start] and [end].
  Future<void> updateActivityTimes(
    String id, {
    required DateTime start,
    required DateTime end,
  }) async {
    final path = activityPath(id);
    final request = await buildWrite(
      path,
      method: 'PATCH',
      body: {'start': _wireTime(start), 'end': _wireTime(end)},
    );
    _requireAccepted(path, await send(request));
  }

  /// Adds a workout to [dayKey] from [start] to [end] in [sportId].
  Future<void> createActivity({
    required String dayKey,
    required DateTime start,
    required DateTime end,
    required String sportId,
  }) async {
    const path = '/api/activities';
    final request = await buildJsonPost(path, {
      'dayKey': dayKey,
      'start': _wireTime(start),
      'end': _wireTime(end),
      'sportId': sportId,
    });
    _requireAccepted(path, await send(request));
  }

  /// Deletes a recorded workout; the server keeps it restorable.
  Future<void> deleteActivity(String id) async {
    final path = activityPath(id);
    final request = await buildWrite(path, method: 'DELETE');
    _requireAccepted(path, await send(request));
  }

  /// Puts a deleted workout back.
  Future<void> restoreActivity(String id) async {
    final path = '${activityPath(id)}/restore';
    final request = await buildWrite(path, method: 'POST');
    _requireAccepted(path, await send(request));
  }

  /// Accepts a suggested workout as a recorded workout.
  Future<void> keepActivity(String id) async {
    final path = '${activityPath(id)}/keep';
    final request = await buildWrite(path, method: 'POST');
    _requireAccepted(path, await send(request));
  }

  /// Reads the workout suggestions. The route's shape is not pinned, so the
  /// list is read from `suggestions` and each item is parsed defensively;
  /// malformed items are skipped.
  Future<List<WorkoutSuggestion>> fetchSuggestions() async {
    final data = await getJsonObject(suggestionsPath);
    return parseModel(suggestionsPath, () {
      final raw = data['suggestions'];
      if (raw is! List) return const <WorkoutSuggestion>[];
      return <WorkoutSuggestion>[
        for (final item in raw)
          if (WorkoutSuggestion.tryParse(item) case final suggestion?)
            suggestion,
      ];
    });
  }

  /// Dismisses one suggested workout without recording it.
  Future<void> dismissSuggestion(String id) async {
    final path = '$suggestionsPath/${ApiPath.segment(id)}/dismiss';
    final request = await buildWrite(path, method: 'POST');
    _requireAccepted(path, await send(request));
  }

  static String _wireTime(DateTime instant) =>
      instant.toUtc().toIso8601String();

  /// A write that answers no body succeeds on any 2xx status.
  void _requireAccepted(String path, Response<dynamic> response) {
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) return;
    throw ApiException.forResponse(path: path, response: response);
  }
}
