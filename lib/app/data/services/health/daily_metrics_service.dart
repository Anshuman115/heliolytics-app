import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Daily summaries from `GET /api/daily-metrics`.
class DailyMetricsService extends ApiService {
  DailyMetricsService(super.config, {super.dio, super.policy, super.signer});

  static const path = '/api/daily-metrics';
  static const int maxSummaryDays = 366;

  /// The days of history a day's baseline, trend and dots read, the day
  /// included. Every reader uses this one window, so the requests are
  /// identical and share one GET.
  static const int historyDays = 30;

  /// The first day of the shared history window that ends on [dayKey].
  static String historyFrom(String dayKey) =>
      shiftDayKey(dayKey, 1 - historyDays);

  Future<List<DayMetric>> fetchRange({
    required String from,
    required String to,
  }) async {
    _checkRange(path, from: from, to: to, cap: maxSummaryDays);
    final data = await getJsonObject(path, query: {'from': from, 'to': to});
    return parseModel(path, () {
      final days = requireList(data, 'days', path);
      return days
          .map((e) => DayMetric.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    });
  }

  Future<DayMetric?> fetchDay(String dayKey) async {
    final days = await fetchRange(from: dayKey, to: dayKey);
    return days.isEmpty ? null : days.first;
  }

  void _checkRange(
    String path, {
    required String from,
    required String to,
    required int cap,
  }) {
    final DateTime start;
    final DateTime end;
    try {
      start = dayKeyToDate(from);
      end = dayKeyToDate(to);
    } on FormatException catch (error) {
      throw ApiException.malformed(path: path, cause: error);
    }
    if (end.isBefore(start)) {
      throw ApiException.malformed(
        path: path,
        cause: const FormatException('Invalid date range'),
      );
    }
    if (end.difference(start).inDays + 1 > cap) {
      throw ApiException.malformed(
        path: path,
        cause: FormatException('Range exceeds $cap days'),
      );
    }
  }
}
