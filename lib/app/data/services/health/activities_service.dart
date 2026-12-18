import 'package:heliolytics/app/data/models/activity_detail.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/services/api/api_path.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Activities from `GET /api/activities` and one workout's detail from
/// `GET /api/activities/{id}`.
class ActivitiesService extends ApiService {
  ActivitiesService(super.config, {super.dio, super.policy, super.signer});

  /// The route fixture that stands in while `GET /api/activities/{id}` answers
  /// 404.
  static const String detailFixture = 'activities-id';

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

  /// One workout's detail. The route is not served yet, so its fixture stands
  /// in on a 404 without an error body.
  Future<ActivityDetail> fetchDetail(String id) async {
    final path = '/api/activities/${ApiPath.segment(id)}';
    final data = await getJsonObjectOrFixture(path, fixture: detailFixture);
    return parseModel(path, () => ActivityDetail.fromJson(data));
  }
}
