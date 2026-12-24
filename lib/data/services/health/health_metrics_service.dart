import 'package:heliolytics/data/models/breathing_day.dart';
import 'package:heliolytics/data/models/distance_day.dart';
import 'package:heliolytics/data/models/floors_day.dart';
import 'package:heliolytics/data/models/habit_age_week.dart';
import 'package:heliolytics/data/models/on_your_feet_day.dart';
import 'package:heliolytics/data/models/regularity_day.dart';
import 'package:heliolytics/data/models/vo2_max_day.dart';
import 'package:heliolytics/data/services/api/api_service.dart';

/// The metric detail routes the All metrics list and the Habit Age page read
/// that no other service owns: VO2 max, regularity, breathing disturbances,
/// distance, floors, on your feet and Habit Age.
///
/// Recovery time is read through the recovery time service, which owns that
/// route.
class HealthMetricsService extends ApiService {
  HealthMetricsService(super.server, {super.dio, super.policy});

  static const String vo2MaxPath = '/api/vo2max';
  static const String regularityPath = '/api/regularity';
  static const String breathingPath = '/api/breathing';
  static const String distancePath = '/api/distance';
  static const String floorsPath = '/api/floors';
  static const String onYourFeetPath = '/api/on-your-feet';
  static const String habitAgePath = '/api/habit-age';

  Future<Vo2MaxDay> fetchVo2Max(String dayKey) =>
      _fetchDay(path: vo2MaxPath, dayKey: dayKey, parse: Vo2MaxDay.fromJson);

  Future<RegularityDay> fetchRegularity(String dayKey) => _fetchDay(
    path: regularityPath,
    dayKey: dayKey,
    parse: RegularityDay.fromJson,
  );

  Future<BreathingDay> fetchBreathing(String dayKey) => _fetchDay(
    path: breathingPath,
    dayKey: dayKey,
    parse: BreathingDay.fromJson,
  );

  Future<DistanceDay> fetchDistance(String dayKey) => _fetchDay(
    path: distancePath,
    dayKey: dayKey,
    parse: DistanceDay.fromJson,
  );

  Future<FloorsDay> fetchFloors(String dayKey) => _fetchDay(
    path: floorsPath,
    dayKey: dayKey,
    parse: FloorsDay.fromJson,
  );

  Future<OnYourFeetDay> fetchOnYourFeet(String dayKey) => _fetchDay(
    path: onYourFeetPath,
    dayKey: dayKey,
    parse: OnYourFeetDay.fromJson,
  );

  Future<HabitAgeWeek> fetchHabitAge(String dayKey) => _fetchDay(
    path: habitAgePath,
    dayKey: dayKey,
    parse: HabitAgeWeek.fromJson,
  );

  Future<T> _fetchDay<T>({
    required String path,
    required String dayKey,
    required T Function(Map<String, dynamic>) parse,
  }) async {
    final data = await getJsonObject(path, query: {'date': dayKey});
    return parseModel(path, () => parse(data));
  }
}
