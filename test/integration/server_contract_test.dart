// Checks that every read the app makes can be parsed from a real server's
// reply. It needs a local backend with data and is skipped by the default run
// (dart_test.yaml), so CI never runs it. It only reads.
//
//   fvm flutter test --run-skipped --tags local-backend \
//     --dart-define=HELIOLYTICS_TEST_API_URL=http://127.0.0.1:18099 \
//     --dart-define=HELIOLYTICS_TEST_TOKEN=... \
//     --dart-define=HELIOLYTICS_TEST_SEED_FROM=2026-12-10 \
//     --dart-define=HELIOLYTICS_TEST_SEED_TO=2026-12-23 \
//     test/integration/server_contract_test.dart
@Tags(['local-backend'])
library;

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/compare_series.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/models/rewards.dart';
import 'package:heliolytics/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/check_ins_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/energy_service.dart';
import 'package:heliolytics/data/services/health/goals_service.dart';
import 'package:heliolytics/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/nudges_service.dart';
import 'package:heliolytics/data/services/health/recovery_time_service.dart';
import 'package:heliolytics/data/services/health/rewards_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/steps_service.dart';
import 'package:heliolytics/data/services/health/week_summary_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/strap/battery/battery_history_service.dart';
import 'package:heliolytics/data/services/strap/wear/wear_segments_service.dart';

import '../support/test_server.dart';

const _url = String.fromEnvironment('HELIOLYTICS_TEST_API_URL');
const _token = String.fromEnvironment('HELIOLYTICS_TEST_TOKEN');
const _from = String.fromEnvironment('HELIOLYTICS_TEST_SEED_FROM');
const _to = String.fromEnvironment('HELIOLYTICS_TEST_SEED_TO');

/// Routes the app reads quietly until milestone M3 builds them.
const _planned = {
  'energy',
  'vo2 max',
  'heart points',
  'active minutes',
  'habit age',
  'nudges',
  'rewards',
  'badges',
  'best',
  'release',
};

void main() {
  if (_url.isEmpty || _token.isEmpty || _from.isEmpty || _to.isEmpty) {
    test('server contract prerequisites', () {
      fail('Set the HELIOLYTICS_TEST_* defines; see the top of this file.');
    });
    return;
  }
  const policy = ApiEndpointPolicy.development;
  final server = testServer(url: _url, token: _token);
  final dio = Dio(BaseOptions(validateStatus: (_) => true));
  final activities = ActivitiesService(server, dio: dio, policy: policy);
  final checkIns = CheckInsService(server, dio: dio, policy: policy);
  final daily = DailyMetricsService(server, dio: dio, policy: policy);
  final energy = EnergyService(server, dio: dio, policy: policy);
  final goals = GoalsService(server, dio: dio, policy: policy);
  final health = HealthMetricsService(server, dio: dio, policy: policy);
  final series = MetricSeriesService(server, dio: dio, policy: policy);
  final notes = NotesService(server, dio: dio, policy: policy);
  final nudges = NudgesService(server, dio: dio, policy: policy);
  final recovery = RecoveryTimeService(server, dio: dio, policy: policy);
  final rewards = RewardsService(server, dio: dio, policy: policy)
    ..fixturesAllowed = false;
  final release = ReleaseService(server, dio: dio, policy: policy)
    ..fixturesAllowed = false;
  final sleep = SleepService(server, dio: dio, policy: policy);
  final steps = StepsService(server, dio: dio, policy: policy);
  final week = WeekSummaryService(server, dio: dio, policy: policy);
  final normal = YourNormalService(server, dio: dio, policy: policy);
  final battery = BatteryHistoryService(server, dio: dio, policy: policy);
  final wear = WearSegmentsService(server, dio: dio, policy: policy);
  health.fixturesAllowed = false;

  /// A read either parses, or the server says plainly that it has nothing.
  void reads(String name, Future<void> Function() read) {
    test('$name parses', () async {
      try {
        await read();
      } on ApiException catch (error) {
        if (error.isUnservedRoute && _planned.contains(name)) return;
        fail('$name: ${error.type.name} ${error.statusCode} ${error.cause}');
      }
    });
  }

  /// [read] over a full day, the last day and a day long before any data.
  void daily3(String name, Future<void> Function(String day) read) {
    reads(name, () async {
      for (final day in [_from, _to, shiftDayKey(_from, -400)]) {
        await read(day);
      }
    });
  }

  daily3('daily metrics', daily.fetchDay);
  daily3('activities', activities.fetchDay);
  daily3('sleep', sleep.fetchDay);
  daily3('night vitals', sleep.fetchNightVitals);
  daily3('sleep score', sleep.fetchScore);
  daily3('morning summary', sleep.fetchMorningSummary);
  daily3('steps', steps.fetchDay);
  daily3('distance', health.fetchDistance);
  daily3('floors', health.fetchFloors);
  daily3('on your feet', health.fetchOnYourFeet);
  daily3('regularity', health.fetchRegularity);
  daily3('breathing', health.fetchBreathing);
  daily3('recovery time', recovery.fetchDay);
  daily3('your normal', normal.fetchDay);
  daily3('notes', notes.fetchDay);
  daily3('check-in', checkIns.fetchDay);
  daily3('heart rate', series.fetchHrDetail);
  daily3('temperature', series.fetchTemperatureForDay);
  daily3('series', series.fetchSeriesForDay);
  daily3('wear', (day) => wear.fetch(date: day));
  daily3('energy', (day) => energy.fetchDay(day, allowFixture: false));
  daily3('vo2 max', (day) => health.fetchVo2Max(day, allowFixture: false));
  daily3(
    'heart points',
    (day) => health.fetchHeartPoints(day, allowFixture: false),
  );
  daily3(
    'active minutes',
    (day) => health.fetchActiveMinutes(day, allowFixture: false),
  );
  daily3('nudges', (day) => nudges.fetchHealthDay(day, allowFixture: false));

  reads('wear range', () => wear.fetchRange(from: _from, to: _to));
  reads('battery history', () => battery.fetch(from: _from, to: _to));
  reads('goals', goals.fetch);
  reads('sleep plan', sleep.fetchPlan);
  reads('deleted sleep', sleep.fetchDeleted);
  reads('workout suggestions', activities.fetchSuggestions);
  reads('week summary', () => week.fetchWeek(_monday(_from)));
  reads('habit age', () => health.fetchHabitAge(_monday(_from)));
  reads('rewards', rewards.fetch);
  reads('badges', rewards.fetchBadges);
  reads('best', () => rewards.fetchBest(BestKind.values.first));
  reads('release', release.latest);
  reads('heart zones', () async {
    HrZones.fromJson(await activities.getJsonObject('/api/hr-zones'));
  });
  reads('sleep times', () async {
    final night = await sleep.fetchDay(_from);
    await sleep.fetchTimes((night!.main!).id!);
  });
  reads('compare', () async {
    for (final range in CompareRange.values) {
      for (final other in ['sleepScore', 'restingHr', 'stressAvg', 'steps']) {
        await series.fetchCompare(
          metricA: 'hrv',
          metricB: other,
          range: range,
        );
      }
    }
  });
  reads('year trend', () async {
    for (final id in ['readiness', 'sleepScore', 'hrv']) {
      await series.fetchYearTrend(id);
    }
  });
  reads('every activity detail', () async {
    final list = await activities.fetchRange(_from, _to);
    for (final activity in list) {
      await activities.fetchDetail(activity.id!);
    }
  });
}

String _monday(String day) => shiftDayKey(day, 1 - dayKeyToDate(day).weekday);
