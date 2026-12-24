import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/steps.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/models/wear_segments.dart';
import 'package:heliolytics/data/models/week_summary.dart';
import 'package:heliolytics/data/models/your_normal.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/steps_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/health/week_summary_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/strap/wear/wear_segments_service.dart';

/// Supporting reads fail independently of Today's saved day bundle.
class TodayCardsService {
  TodayCardsService({
    required NotesService notes,
    required StepsService steps,
    required WeekSummaryService week,
    required TrendsService trends,
    required YourNormalService normal,
    required WearSegmentsService wear,
  }) : _notes = notes,
       _steps = steps,
       _week = week,
       _trends = trends,
       _normal = normal,
       _wear = wear;

  final NotesService _notes;
  final StepsService _steps;
  final WeekSummaryService _week;
  final TrendsService _trends;
  final YourNormalService _normal;
  final WearSegmentsService _wear;

  // Body has its own Retry, so a failed read must reach the caller.
  Future<YourNormal?> normal(String day) =>
      unlessUnserved<YourNormal?>(() => _normal.fetchDay(day), null);

  Future<DayNotes?> notes(String day) =>
      _optional('notes', () => _notes.fetchDay(day));

  Future<StepsDay?> steps(String day) =>
      _optional('steps', () => _steps.fetchDay(day));

  Future<WeekSummary?> week(String day) => _optional(
    'week',
    () => _week.fetchWeek(weekStartKey(day, startWeekday: displayWeekStartDay())),
  );

  Future<StressDaySummary?> stress(String day) =>
      _optional('stress', () => _trends.stressDay(day));

  Future<WearSegmentsDay?> wear(String day) =>
      _optional('wear segments', () => _wear.fetch(date: day));

  Future<T?> _optional<T>(String name, Future<T> Function() read) async {
    try {
      return await read();
    } catch (error) {
      AppLogger.instance.log('Today $name failed', tag: 'today', error: error);
      return null;
    }
  }
}
