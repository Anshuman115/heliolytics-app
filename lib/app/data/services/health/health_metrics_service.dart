import 'package:heliolytics/app/data/models/active_minutes_day.dart';
import 'package:heliolytics/app/data/models/breathing_day.dart';
import 'package:heliolytics/app/data/models/distance_day.dart';
import 'package:heliolytics/app/data/models/floors_day.dart';
import 'package:heliolytics/app/data/models/habit_age_week.dart';
import 'package:heliolytics/app/data/models/heart_points_day.dart';
import 'package:heliolytics/app/data/models/on_your_feet_day.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/models/vo2_max_day.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The metric detail routes the All metrics list and the Habit Age page read
/// that no other service owns: VO2 max, regularity, breathing disturbances,
/// heart points, active minutes, distance, floors, on your feet and Habit Age.
///
/// Regularity and breathing are served live. The other routes are not
/// registered on the server yet, so a 404 without an error body returns that
/// metric's bundled fixture. Every other failure is rethrown unchanged. Energy
/// and recovery time are read through the energy service and the recovery
/// time service, which own those routes.
class HealthMetricsService extends ApiService {
  HealthMetricsService(super.config, {super.dio, super.policy, super.signer});

  static const String vo2MaxPath = '/api/vo2max';
  static const String regularityPath = '/api/regularity';
  static const String breathingPath = '/api/breathing';
  static const String heartPointsPath = '/api/heart-points';
  static const String activeMinutesPath = '/api/active-minutes';
  static const String distancePath = '/api/distance';
  static const String floorsPath = '/api/floors';
  static const String onYourFeetPath = '/api/on-your-feet';
  static const String habitAgePath = '/api/habit-age';

  Future<Vo2MaxDay> fetchVo2Max(String dayKey, {bool allowFixture = true}) =>
      _fetchDay(
        path: vo2MaxPath,
        fixture: 'vo2max',
        dayKey: dayKey,
        allowFixture: allowFixture,
        parse: Vo2MaxDay.fromJson,
      );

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

  Future<HeartPointsDay> fetchHeartPoints(
    String dayKey, {
    bool allowFixture = true,
  }) => _fetchDay(
    path: heartPointsPath,
    fixture: 'heart-points',
    dayKey: dayKey,
    allowFixture: allowFixture,
    parse: HeartPointsDay.fromJson,
  );

  Future<ActiveMinutesDay> fetchActiveMinutes(
    String dayKey, {
    bool allowFixture = true,
  }) => _fetchDay(
    path: activeMinutesPath,
    fixture: 'active-minutes',
    dayKey: dayKey,
    allowFixture: allowFixture,
    parse: ActiveMinutesDay.fromJson,
  );

  Future<DistanceDay> fetchDistance(String dayKey, {bool allowFixture = true}) =>
      _fetchDay(
        path: distancePath,
        fixture: 'distance',
        dayKey: dayKey,
        allowFixture: allowFixture,
        parse: DistanceDay.fromJson,
      );

  Future<FloorsDay> fetchFloors(String dayKey, {bool allowFixture = true}) =>
      _fetchDay(
        path: floorsPath,
        fixture: 'floors',
        dayKey: dayKey,
        allowFixture: allowFixture,
        parse: FloorsDay.fromJson,
      );

  Future<OnYourFeetDay> fetchOnYourFeet(
    String dayKey, {
    bool allowFixture = true,
  }) => _fetchDay(
    path: onYourFeetPath,
    fixture: 'on-your-feet',
    dayKey: dayKey,
    allowFixture: allowFixture,
    parse: OnYourFeetDay.fromJson,
  );

  Future<HabitAgeWeek> fetchHabitAge(String weekStart) async {
    final data = await getJsonObjectOrFixture(
      habitAgePath,
      query: {'weekStart': weekStart},
      fixture: 'habit-age',
    );
    return parseModel(habitAgePath, () => HabitAgeWeek.fromJson(data));
  }

  Future<T> _fetchDay<T>({
    required String path,
    required String dayKey,
    required T Function(Map<String, dynamic>) parse,
    String? fixture,
    bool allowFixture = true,
  }) async {
    final query = {'date': dayKey};
    final data = fixture == null || !allowFixture
        ? await getJsonObject(path, query: query)
        : await getJsonObjectOrFixture(path, query: query, fixture: fixture);
    return parseModel(path, () => parse(data));
  }
}
