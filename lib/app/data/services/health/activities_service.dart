import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Activities from `GET /api/activities`.
class ActivitiesService extends ApiService {
  ActivitiesService(super.config, {super.dio, super.policy, super.signer});

  Future<List<ActivityMetric>> fetchDay(String dayKey) async {
    const path = '/api/activities';
    final data = await getJsonObject(
      path,
      query: {'from': dayKey, 'to': dayKey},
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
}
