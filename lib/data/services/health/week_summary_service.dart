import 'package:heliolytics/data/models/week_summary.dart';
import 'package:heliolytics/data/services/api/api_service.dart';

/// The week's seven days from `GET /api/week-summary`.
class WeekSummaryService extends ApiService {
  WeekSummaryService(super.server, {super.dio, super.policy});

  static const String path = '/api/week-summary';

  /// The week that starts on [weekStart] and its previous week's totals.
  Future<WeekSummary> fetchWeek(String weekStart) async {
    final data = await getJsonObject(path, query: {'weekStart': weekStart});
    return parseModel(path, () => WeekSummary.fromJson(data));
  }
}
