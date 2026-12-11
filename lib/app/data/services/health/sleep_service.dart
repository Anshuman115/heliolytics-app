import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Sleep days from `GET /api/sleep` and the sleep plan from
/// `GET /api/sleep-plan`.
///
/// The plan route is not registered on the server yet, so a 404 without an
/// error body returns the bundled `sleep-plan` fixture.
class SleepService extends ApiService {
  SleepService(super.config, {super.dio, super.policy, super.signer});

  static const String planPath = '/api/sleep-plan';
  static const String planFixture = 'sleep-plan';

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

  /// The plan the Evening row counts down to.
  Future<SleepPlan> fetchPlan() async {
    final data = await getJsonObjectOrFixture(planPath, fixture: planFixture);
    return parseModel(planPath, () => SleepPlan.fromJson(data));
  }
}
