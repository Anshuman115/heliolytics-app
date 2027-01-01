import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/data/models/ai_chat.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The metrics with a page for one day and none on the Trends tab.
const Map<String, String Function(String dayKey)> _dayPages = {
  'steps': Routes.steps,
  'regularity': Routes.regularity,
  'sleepWithNapsMins': Routes.night,
  'sleepDeepMins': Routes.night,
  'sleepRemMins': Routes.night,
};

/// The server's metric ids and the Trends link each one opens.
const Map<String, String> _trendLinks = {
  'readiness': 'recovery',
  'sleepScore': 'sleep',
  'hrv': 'hrv',
  'restingHr': 'rhr',
  'stressAvg': 'stress',
  'sleepMins': 'sleepHrs',
  'timeInBedMins': 'inBed',
  'sleepEfficiencyPct': 'efficiency',
  'respRate': 'breath',
  'spo2Avg': 'spo2',
  'skinTempDeviationC': 'temp',
  'avgHr': 'avgHr',
  'trainingLoad': 'load',
  'dayCaloriesKcal': 'calories',
};

/// Opens the page that shows [source], or null when the app has none for it.
void Function()? sourceOpener(AiSource source) {
  final day = source.to;
  final id = source.id;
  return switch (source.kind) {
    'day' when day != null => _tab(NavTab.today, day),
    'night' when day != null => _page(Routes.night(day)),
    'workout' when id != null => _page(Routes.workoutSummary(id)),
    'workouts' => _page(Routes.allWorkouts),
    'profile' => _page(Routes.profileEdit),
    'journal' => _page(Routes.journal),
    'metric' || 'trend' when day != null => _metric(source, day),
    _ => null,
  };
}

void Function() _page(String route) =>
    () => unawaited(Get.toNamed<void>(route));

void Function() _tab(NavTab tab, String day) =>
    () => unawaited(Get.find<ShellNavController>().open(tab, dayKey: day));

void Function()? _metric(AiSource source, String day) {
  final page = _dayPages[source.metric];
  if (page != null) return _page(page(day));
  final link = _trendLinks[source.metric];
  if (link == null) return null;
  return () => unawaited(
    Get.find<ShellNavController>().open(
      NavTab.trends,
      metric: link,
      dayKey: day,
      period: _periodOf(link, source.from ?? day, day),
    ),
  );
}

/// The shortest Trends period that holds every day read, or the longest one
/// the metric has.
TrendPeriod _periodOf(String link, String from, String to) {
  final days = dayKeyToDate(to).difference(dayKeyToDate(from)).inDays + 1;
  final longest = TrendsMetric.fromLinkId(link)!.hasYear
      ? TrendPeriod.year
      : TrendPeriod.sixMonths;
  return TrendPeriod.values.firstWhere(
    (period) => period.days >= days || period == longest,
  );
}
