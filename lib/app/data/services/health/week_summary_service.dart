import 'package:heliolytics/app/data/models/week_summary.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The week's seven days from `GET /api/week-summary`.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `week-summary` fixture.
class WeekSummaryService extends ApiService {
  WeekSummaryService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/week-summary';
  static const String fixture = 'week-summary';

  /// The week that starts on [weekStart] and its previous week's totals.
  Future<WeekSummary> fetchWeek(String weekStart) async {
    final data = await getJsonObjectOrFixture(
      path,
      query: {'weekStart': weekStart},
      fixture: fixture,
    );
    return parseModel(path, () => WeekSummary.fromJson(data));
  }
}
