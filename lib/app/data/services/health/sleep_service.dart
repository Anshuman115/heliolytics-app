import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Sleep days from `GET /api/sleep`.
class SleepService extends ApiService {
  SleepService(super.config, {super.dio, super.policy, super.signer});

  Future<SleepDay?> fetchDay(String dayKey) async {
    const path = '/api/sleep';
    final data = await getJsonObject(
      path,
      query: {'from': dayKey, 'to': dayKey},
    );
    return parseModel(path, () {
      final days = requireList(data, 'days', path);
      if (days.isEmpty) return null;
      return SleepDay.fromJson(Map<String, dynamic>.from(days.first as Map));
    });
  }
}
