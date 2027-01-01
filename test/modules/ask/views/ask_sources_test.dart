import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/data/models/ai_chat.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/ask/views/ask_sources.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../support/getx_test_helpers.dart';
import '../ask_test_support.dart';

class _MockNav extends Mock implements ShellNavController {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});
  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

const _from = '2026-12-14';
const _to = '2026-12-26';

AiSource _source(String kind, {String? metric, String? id, String? from}) =>
    AiSource(
      kind: kind,
      label: '',
      metric: metric,
      id: id,
      from: from ?? _from,
      to: _to,
    );

void main() {
  tearDown(resetGetx);

  testWidgets('sources with their own page open it', (tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/home',
        getPages: [
          GetPage<void>(name: '/home', page: () => const SizedBox()),
          ...otherPages,
        ],
      ),
    );
    final pages = {
      _source('night'): Routes.night(_to),
      _source('workout', id: 'w7'): Routes.workoutSummary('w7'),
      _source('workouts'): Routes.allWorkouts,
      _source('profile'): Routes.profileEdit,
      _source('journal'): Routes.journal,
      _source('metric', metric: 'steps'): Routes.steps(_to),
      _source('trend', metric: 'regularity'): Routes.regularity(_to),
      _source('metric', metric: 'sleepDeepMins'): Routes.night(_to),
      _source('metric', metric: 'sleepWithNapsMins'): Routes.night(_to),
      _source('trend', metric: 'sleepWithNapsMins'): Routes.night(_to),
    };
    for (final MapEntry(key: source, value: route) in pages.entries) {
      sourceOpener(source)!();
      await tester.pumpAndSettle();
      expect(Get.currentRoute, route);
      Get.back<void>();
      await tester.pumpAndSettle();
    }
  });

  test('sources without a page are not links', () {
    expect(sourceOpener(_source('a newer kind')), isNull);
    expect(sourceOpener(_source('metric', metric: 'a newer one')), isNull);
    expect(sourceOpener(_source('workout')), isNull);
  });

  group('on a tab', () {
    late _MockNav nav;

    setUp(() {
      nav = _MockNav();
      Get.put<ShellNavController>(nav);
      registerFallbackValue(NavTab.trends);
      when(
        () => nav.open(
          any(),
          metric: any(named: 'metric'),
          dayKey: any(named: 'dayKey'),
          period: any(named: 'period'),
        ),
      ).thenAnswer((_) async {});
    });

    test('a day opens Today on that day', () {
      sourceOpener(_source('day'))!();
      verify(() => nav.open(NavTab.today, dayKey: _to)).called(1);
    });

    test('a metric opens Trends, for every one the server names', () {
      const ids = [
        'readiness',
        'sleepScore',
        'hrv',
        'restingHr',
        'stressAvg',
        'sleepMins',
        'timeInBedMins',
        'sleepEfficiencyPct',
        'respRate',
        'spo2Avg',
        'skinTempDeviationC',
        'avgHr',
        'trainingLoad',
        'dayCaloriesKcal',
      ];
      for (final id in ids) {
        sourceOpener(_source('metric', metric: id))!();
      }
      final opened = verify(
        () => nav.open(
          NavTab.trends,
          metric: captureAny(named: 'metric'),
          dayKey: _to,
          period: any(named: 'period'),
        ),
      ).captured;
      expect(opened.toSet(), hasLength(ids.length));
      for (final link in opened) {
        expect(TrendsMetric.fromLinkId(link as String), isNotNull);
      }
    });

    test('a trend opens the shortest period that holds its days', () {
      final periods = {
        '2026-12-20': TrendPeriod.week,
        '2026-12-19': TrendPeriod.values[TrendPeriod.week.index + 1],
        '2024-01-01': TrendPeriod.year,
      };
      for (final MapEntry(key: from, value: period) in periods.entries) {
        sourceOpener(_source('trend', metric: 'hrv', from: from))!();
        verify(
          () => nav.open(
            NavTab.trends,
            metric: 'hrv',
            dayKey: _to,
            period: period,
          ),
        ).called(1);
      }
    });
  });
}
