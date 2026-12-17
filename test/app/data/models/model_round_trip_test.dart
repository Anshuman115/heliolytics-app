import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/active_minutes_day.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/heart_points_day.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/recovery_baseline.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/sleep_score.dart';
import 'package:heliolytics/app/data/models/strap_readiness.dart';
import 'package:heliolytics/app/data/models/year_trend.dart';

Map<String, dynamic> _dayJson() => {
  'dayKey': '2026-08-01',
  'steps': 4321,
  'avgHr': 61.4,
  'restingHr': 52.3,
  'hrvRmssd': 52.7,
  'respRate': 14.2,
  'spo2Avg': 97.1,
  'spo2Samples': 12,
  'stressAvg': 23.6,
  'skinTempNightC': 32.12,
  'skinTempDeviationC': -0.21,
  'sleepScore': 82,
  'sleepMins': 430,
  'sleepDeepMins': 80,
  'sleepRemMins': 90,
  'sleepLightMins': 230,
  'sleepWakeMins': 30,
  'timeInBedMins': 460,
  'sleepEfficiencyPct': 93,
  'workoutCount': 1,
  'autoActivityCount': 1,
  'workoutCalories': 320,
  'dayCaloriesKcal': 2480,
  'trainingLoad': 41.7,
  'paiScore': 77,
  'readiness': 68,
  'readinessBand': 'good',
  'readinessComponents': {
    'status': 'scored',
    'baselineNights': 21,
    'flags': ['missing:resp_rate'],
    'components': [
      {
        'name': 'hrv',
        'value': 52,
        'delta': 6,
        'center': 52,
        'sd': 6,
        'n': 14,
        'z': 0.4,
        'series7': [50, 53, 49, 52, 51, 54, 52],
        'effect': 'helping',
      },
    ],
  },
  'verdict': 'Train',
  'recoveryBaseline': null,
  'strapReadiness': null,
};

Map<String, dynamic> _stageJson({int type = 5}) => {
  'start': '2026-07-31T21:00:00.000Z',
  'end': '2026-07-31T21:05:00.000Z',
  'type': type,
};

Map<String, dynamic> _sessionJson({bool nap = false}) => {
  'startedAt': nap ? '2026-08-01T12:00:00.000Z' : '2026-07-31T21:00:00.000Z',
  'endedAt': nap ? '2026-08-01T12:40:00.000Z' : '2026-08-01T05:10:00.000Z',
  'score': nap ? null : 82,
  'totalMins': nap ? 40 : 430,
  'deepMins': nap ? 0 : 80,
  'remMins': nap ? 10 : 90,
  'lightMins': nap ? 30 : 230,
  'wakeMins': nap ? 0 : 30,
  'stagesTruncated': !nap,
  'stages': nap ? <dynamic>[] : [_stageJson()],
};

Map<String, dynamic> _sleepJson() => {
  'dayKey': '2026-08-01',
  'main': _sessionJson(),
  'naps': [_sessionJson(nap: true)],
};

Map<String, dynamic> _activityJson() => {
  'kind': 'auto',
  'dayKey': '2026-08-01',
  'startedAt': '2026-08-01T06:00:00.000Z',
  'endedAt': '2026-08-01T06:30:00.000Z',
  'durationSec': 1800,
  'sportType': 0,
  'sportName': 'Walk',
  'hasDetail': false,
  'calories': null,
  'avgHr': null,
  'maxHr': null,
  'minHr': null,
  'steps': null,
};

void main() {
  test('DayMetric round trips every key', () {
    final json = _dayJson();
    expect(DayMetric.fromJson(json).toJson(), json);
  });

  test('DayMetric keeps explicit nulls and an unknown band', () {
    final json = <String, dynamic>{for (final key in _dayJson().keys) key: null}
      ..['dayKey'] = '2026-08-01'
      ..['spo2Samples'] = 0
      ..['workoutCount'] = 0
      ..['autoActivityCount'] = 0;
    expect(
      DayMetric.fromJson({...json, 'readinessBand': 'unexpected'}).toJson(),
      json,
    );
  });

  test('DayMetric round trips the baseline and the strap estimate', () {
    final json = _dayJson()
      ..['readiness'] = 78
      ..['verdict'] = 'Push'
      ..['recoveryBaseline'] = {'average': 71, 'nightsScored': 26}
      ..['strapReadiness'] = {
        'dayKey': '2026-08-01',
        'score': 91,
        'sleepHrvMs': 62,
        'sleepRhrBpm': 66,
        'components': {
          'hrv': 89,
          'skinTemp': 100,
          'restingHr': 86,
          'breathing': 100,
        },
      };
    expect(DayMetric.fromJson(json).toJson(), json);
  });

  test('a day without the strap estimate or baseline keeps both null', () {
    final day = DayMetric.fromJson(_dayJson());
    expect(day.recoveryBaseline, isNull);
    expect(day.strapReadiness, isNull);
    expect(day.readinessComponents!.contributors.single.name, 'hrv');
  });

  test('a strap estimate keeps unset sub-scores null', () {
    final json = <String, dynamic>{
      'dayKey': '2026-08-01',
      'score': 91,
      'sleepHrvMs': null,
      'sleepRhrBpm': null,
      'components': {
        'hrv': 89,
        'skinTemp': null,
        'restingHr': 86,
        'breathing': 100,
      },
    };
    final strap = StrapReadiness.fromJson(json);
    expect(strap.score, 91);
    expect(strap.sleepHrvMs, isNull);
    expect(strap.components!.skinTemp, isNull);
    expect(strap.toJson(), json);
  });

  test('RecoveryBaseline round trips an unscored baseline', () {
    final json = <String, dynamic>{'average': null, 'nightsScored': 0};
    expect(RecoveryBaseline.fromJson(json).toJson(), json);
  });

  test('ReadinessComponents round trips', () {
    final json = {
      'status': 'calibrating',
      'baselineNights': 6,
      'flags': ['temp_high'],
      'components': <dynamic>[],
    };
    expect(ReadinessComponents.fromJson(json).toJson(), json);
  });

  test('ReadinessContributor round trips a missing value and delta', () {
    final json = <String, dynamic>{
      'name': 'blood_oxygen',
      'value': null,
      'delta': null,
    };
    expect(ReadinessContributor.fromJson(json).toJson(), json);
  });

  test('ReadinessContributor round trips the baseline and seven nights', () {
    final json = <String, dynamic>{
      'name': 'hrv',
      'value': 52,
      'delta': 6,
      'x': 3.9512,
      'center': 3.87,
      'sd': 0.12,
      'n': 14,
      'z': 0.68,
      'sub': 67,
      'weight': 0.3,
      'points': 20.1,
      'series7': [50, 53, 49, 52, 51, 54, 52],
      'effect': 'holdingBackALittle',
    };
    final contributor = ReadinessContributor.fromJson(json);

    expect(contributor.toJson(), json);
    expect(contributor.center, 3.87);
    expect(contributor.n, 14);
    expect(contributor.z, 0.68);
    expect(contributor.series7, [50, 53, 49, 52, 51, 54, 52]);
    expect(contributor.effect, ContributorEffect.holdingBackALittle);
  });

  test('an unknown contributor effect stays null and leaves the key out', () {
    final contributor = ReadinessContributor.fromJson({
      'name': 'hrv',
      'value': 52,
      'effect': 'unexpected',
    });

    expect(contributor.effect, isNull);
    expect(contributor.toJson().containsKey('effect'), isFalse);
  });

  test('ReadinessContributor leaves unserved baseline fields out', () {
    final contributor = ReadinessContributor.fromJson({
      'name': 'hrv',
      'value': 52,
    });

    expect(contributor.toJson(), {'name': 'hrv', 'value': 52, 'delta': null});
  });

  test('ReadinessComponents without flags is a contract error', () {
    final json = {'status': 'calibrating', 'baselineNights': 6};
    expect(
      () => ReadinessComponents.fromJson(json),
      throwsA(isA<MissingRequiredKeysException>()),
    );
  });

  test('SleepStagePoint round trips with UTC times', () {
    final json = _stageJson(type: 4);
    expect(SleepStagePoint.fromJson(json).toJson(), json);
  });

  test('SleepSession round trips a main session', () {
    final json = _sessionJson();
    expect(SleepSession.fromJson(json).toJson(), json);
  });

  test('SleepSession round trips a nap with a null score', () {
    final json = _sessionJson(nap: true);
    expect(SleepSession.fromJson(json).toJson(), json);
  });

  test('SleepSession carries the counted wakes only when served', () {
    final json = _sessionJson()..['wakes'] = 4;
    expect(SleepSession.fromJson(json).toJson(), json);
    expect(
      SleepSession.fromJson(_sessionJson()).toJson().containsKey('wakes'),
      isFalse,
    );
  });

  test('SleepDay round trips main and naps', () {
    final json = _sleepJson();
    expect(SleepDay.fromJson(json).toJson(), json);
  });

  test('SleepDay without naps is a contract error', () {
    final json = _sleepJson()..remove('naps');
    expect(
      () => SleepDay.fromJson(json),
      throwsA(isA<MissingRequiredKeysException>()),
    );
  });

  test('DayMetric carries the sleep debt only when served', () {
    final withDebt = DayMetric.fromJson({..._dayJson(), 'sleepDebtMin': 115});
    expect(withDebt.sleepDebtMin, 115);
    expect(withDebt.toJson()['sleepDebtMin'], 115);
    expect(
      DayMetric.fromJson(_dayJson()).toJson().containsKey('sleepDebtMin'),
      isFalse,
    );
  });

  test('SleepScore round trips a served score', () {
    final json = <String, dynamic>{
      'dayKey': '2026-12-06',
      'score': 81,
      'band': 'good',
      'factors': [
        {
          'key': 'asleep',
          'label': 'Time asleep',
          'value': 462,
          'unit': 'min',
          'need': 480,
          'rating': 'onTrack',
        },
        {
          'key': 'awakeAfterOnset',
          'label': 'Staying asleep',
          'value': 18,
          'unit': 'min',
          'rating': 'helping',
        },
      ],
      'thresholds': {
        'onTrackPct': 90,
        'holdingBackPct': 75,
        'awake': {
          'helpingMaxMin': 20,
          'onTrackMaxMin': 30,
          'holdingBackMaxMin': 45,
        },
      },
    };

    final score = SleepScore.fromJson(json);

    expect(score.hasScore, isTrue);
    expect(score.band, ReadinessBand.good);
    expect(score.factor('asleep')!.need, 480);
    expect(score.factor('awakeAfterOnset')!.rating, SleepFactorRating.helping);
    expect(score.thresholds!.awake!.holdingBackMaxMin, 45);
    expect(score.toJson(), json);
  });

  test('SleepScore keeps a night with no score and no thresholds', () {
    final json = <String, dynamic>{
      'dayKey': '2026-12-06',
      'score': null,
      'factors': <dynamic>[],
    };

    final score = SleepScore.fromJson(json);

    expect(score.hasScore, isFalse);
    expect(score.band, isNull);
    expect(score.factors, isEmpty);
    expect(score.thresholds, isNull);
    expect(score.toJson(), json);
  });

  test('SleepScore drops an unknown factor rating', () {
    final score = SleepScore.fromJson({
      'dayKey': '2026-12-06',
      'score': 40,
      'factors': [
        {'key': 'asleep', 'rating': 'mystery'},
      ],
    });

    expect(score.factor('asleep')!.rating, isNull);
    expect(score.toJson()['factors'], [
      {'key': 'asleep'},
    ]);
  });

  test('SleepPlan round trips a served plan', () {
    final json = <String, dynamic>{
      'sleepNeedMin': 480,
      'targetMin': 480,
      'targetSource': 'goal',
      'wakeWeekday': '06:30',
      'wakeWeekend': '07:30',
      'daysMask': '1111111',
      'windDownLeadMin': 45,
      'bedtime': '22:30',
      'nightsWorn': {'n': 9, 'of': 14},
      'nights': [
        {'dayKey': '2026-12-03', 'result': 'miss'},
        {'dayKey': '2026-12-04', 'result': 'hit'},
      ],
      'updatedAt': '2026-12-05T21:10:00.000Z',
    };
    expect(SleepPlan.fromJson(json).toJson(), json);
  });

  test('SleepPlan drops an unknown target source', () {
    final plan = SleepPlan.fromJson({
      'targetMin': 450,
      'targetSource': 'other',
    });

    expect(plan.targetMin, 450);
    expect(plan.targetSource, isNull);
    expect(plan.toJson(), {'targetMin': 450});
  });

  test('SleepPlan leaves the nights out when the server sends none', () {
    final plan = SleepPlan.fromJson({'bedtime': '22:30'});

    expect(plan.nights, isNull);
    expect(plan.toJson().containsKey('nights'), isFalse);
  });

  test('SleepPlanUpdate round trips the plan fields it sends', () {
    final json = <String, dynamic>{
      'wakeWeekday': '06:45',
      'wakeWeekend': '08:00',
      'daysMask': '1111100',
    };
    expect(SleepPlanUpdate.fromJson(json).toJson(), json);

    final withLead = {...json, 'windDownLeadMin': 30};
    expect(SleepPlanUpdate.fromJson(withLead).toJson(), withLead);
    expect(
      const SleepPlanUpdate(
        wakeWeekday: '06:45',
        wakeWeekend: '08:00',
        daysMask: '1111100',
      ).toJson().containsKey('windDownLeadMin'),
      isFalse,
    );
  });

  test('SleepPlan counts the wind down back from lights out', () {
    final plan = SleepPlan.fromJson({
      'wakeWeekday': '06:30',
      'windDownLeadMin': 35,
      'bedtime': '22:45',
    });
    expect(plan.isSet, isTrue);
    expect(plan.bedtimeMin, 22 * 60 + 45);
    expect(plan.windDownTime, '22:10');

    final pastMidnight = SleepPlan.fromJson({
      'windDownLeadMin': 45,
      'bedtime': '00:20',
    });
    expect(pastMidnight.windDownTime, '23:35');

    expect(SleepPlan.fromJson({'windDownLeadMin': 35}).isSet, isFalse);
    // A saved wake time is a set plan even before lights out is known.
    expect(SleepPlan.fromJson({'wakeWeekday': '07:00'}).isSet, isTrue);
    expect(SleepPlan.fromJson(const {}).windDownTime, isNull);
  });

  test('SleepPlan counts the default lead while none is saved', () {
    final plan = SleepPlan.fromJson({'bedtime': '23:15'});
    expect(plan.windDownLeadMin, isNull);
    expect(plan.effectiveWindDownLeadMin, SleepPlan.defaultWindDownLeadMin);
    expect(plan.windDownTime, '22:30');
    expect(plan.windDownMin, 22 * 60 + 30);

    final saved = SleepPlan.fromJson({
      'windDownLeadMin': 15,
      'bedtime': '23:15',
    });
    expect(saved.effectiveWindDownLeadMin, 15);
    expect(saved.windDownTime, '23:00');
  });

  test('SleepPlanNights is learning until every night is worn', () {
    expect(const SleepPlanNights(n: 9, of: 14).isLearning, isTrue);
    expect(const SleepPlanNights(n: 14, of: 14).isLearning, isFalse);
  });

  test('ActivityMetric round trips a nullable auto activity', () {
    final json = _activityJson();
    expect(ActivityMetric.fromJson(json).toJson(), json);
  });

  test('ActivityMetric round trips a workout', () {
    final json = {
      ..._activityJson(),
      'kind': 'workout',
      'sportName': 'Outdoor Run',
      'hasDetail': true,
      'calories': 320,
      'avgHr': 142,
      'maxHr': 171,
      'minHr': 58,
      'steps': 5400,
    };
    expect(ActivityMetric.fromJson(json).toJson(), json);
  });

  test('DayBundle round trips all three endpoints', () {
    final json = <String, dynamic>{
      'day': _dayJson(),
      'sleep': _sleepJson(),
      'activities': [_activityJson()],
    };
    expect(DayBundle.fromJson(json).toJson(), json);
  });

  test('YearTrend round trips the weekly points and counts', () {
    final json = <String, dynamic>{
      'metricId': 'readiness',
      'range': 'year',
      'from': '2025-12-01',
      'to': '2026-11-30',
      'label': 'Last 12 months',
      'points': [
        {'weekStart': '2026-11-24', 'avg': 51.2, 'daysWithData': 7},
        {'weekStart': '2026-11-17', 'avg': null, 'daysWithData': 0},
        {'weekStart': '2026-11-10', 'avg': 49.8, 'daysWithData': 0},
      ],
      'counts': {'good': 31, 'fair': 14, 'low': 7},
    };

    final trend = YearTrend.fromJson(json);

    expect(trend.toJson(), json);
    expect(trend.totalWeeks, 3);
    expect(trend.weeksWithData, 2);
    expect(trend.average, closeTo(50.5, 0.001));
    expect(trend.minAverage, 49.8);
    expect(trend.maxAverage, 51.2);
  });

  test('YearTrend without a label drops the key from its JSON', () {
    final json = <String, dynamic>{
      'metricId': 'readiness',
      'range': 'year',
      'from': '2025-12-01',
      'to': '2026-11-30',
      'points': [
        {'weekStart': '2026-11-24', 'avg': 51.2},
      ],
      'counts': <String, dynamic>{'good': 0, 'fair': 0, 'low': 0},
    };
    final trend = YearTrend.fromJson(json);

    expect(trend.label, isNull);
    expect(trend.toJson(), isNot(contains('label')));
    expect(trend.points.single.daysWithData, 0);
    expect(trend.minAverage, 51.2);
    expect(trend.maxAverage, 51.2);
  });

  test('YearTrend with no weeks has no averages', () {
    final trend = YearTrend.fromJson(<String, dynamic>{
      'metricId': 'readiness',
      'range': 'year',
      'from': '2025-12-01',
      'to': '2026-11-30',
      'points': <dynamic>[],
      'counts': <String, dynamic>{'good': 0, 'fair': 0, 'low': 0},
    });

    expect(trend.totalWeeks, 0);
    expect(trend.weeksWithData, 0);
    expect(trend.average, isNull);
    expect(trend.minAverage, isNull);
    expect(trend.maxAverage, isNull);
  });

  test('HeartPointsDay round trips the seven day bars', () {
    final json = <String, dynamic>{
      'dayKey': '2026-12-06',
      'points': 14,
      'total7': 86,
      'aim': 100,
      'sources': [
        {
          'kind': 'workout',
          'label': 'Outdoor run',
          'points': 11,
          'refId': 'act_01J',
        },
      ],
      'days7': [
        {'dayKey': '2026-11-30', 'points': 9},
        {'dayKey': '2026-12-06', 'points': 14},
      ],
      'series30': [
        {'dayKey': '2026-11-07', 'total7': 74},
      ],
    };

    final day = HeartPointsDay.fromJson(json);

    expect(day.days7.first.points, 9);
    expect(day.days7.last.dayKey, '2026-12-06');
    expect(day.toJson(), json);
  });

  test('ActiveMinutesDay round trips the day bars and the aim day', () {
    final json = <String, dynamic>{
      'dayKey': '2026-12-06',
      'moderate': 38,
      'vigorous': 12,
      'hourly': [
        {'hour': 7, 'moderate': 14, 'vigorous': 0},
      ],
      'total7': 164,
      'aim': 150,
      'fromHrMin': 12,
      'aimMetOn': '2026-12-05',
      'days7': [
        {'dayKey': '2026-11-30', 'moderate': 14, 'vigorous': 0},
        {'dayKey': '2026-12-06', 'moderate': 38, 'vigorous': 12},
      ],
      'series30': [
        {'dayKey': '2026-11-07', 'total7': 140},
      ],
    };

    final day = ActiveMinutesDay.fromJson(json);

    expect(day.fromHrMin, 12);
    expect(day.aimMetOn, '2026-12-05');
    expect(day.days7.last.vigorous, 12);
    expect(day.toJson(), json);
  });

  test('ActiveMinutesDay leaves an unset aim day out of its JSON', () {
    final day = ActiveMinutesDay.fromJson(<String, dynamic>{
      'dayKey': '2026-12-06',
    });

    expect(day.fromHrMin, isNull);
    expect(day.aimMetOn, isNull);
    expect(day.toJson(), isNot(contains('fromHrMin')));
    expect(day.toJson(), isNot(contains('aimMetOn')));
  });
}
