// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../core/support/screen_harness.dart';
import 'trends_shared_fixtures.dart';

void main() {
  setUpAll(() => registerFallbackValue(TrendPeriod.day));

  screenCaptureTests('trends/trends-shared', {
    'day-no-reading': () => _view(SharedScenario.dayNoReading),
    'day-summary-only': () => _view(SharedScenario.daySummaryOnly),
    'metric-info-sheet': () => _view(SharedScenario.infoSheet, infoSheet: true),
    'no-day-data': () => _view(SharedScenario.noDayData),
    'page-error': () => const _PageErrorMonth(),
    'page-loading': () => _view(SharedScenario.pageLoading),
    'series-error': () => _view(SharedScenario.seriesError),
    'trend-empty': () =>
        _view(SharedScenario.trendEmpty, period: TrendPeriod.month),
    'trend-error': () =>
        _view(SharedScenario.trendError, period: TrendPeriod.month),
    'trend-loading': () =>
        _view(SharedScenario.trendLoading, period: TrendPeriod.month),
    'unknown-metric': () => _view(SharedScenario.unknown),
  });
}

Widget _view(
  SharedScenario scenario, {
  TrendPeriod period = TrendPeriod.day,
  bool infoSheet = false,
}) {
  sharedControllerSync(
    scenario: scenario,
    period: period,
    infoSheet: infoSheet,
  );
  return const TrendsView();
}

/// The page-error frame draws with M selected, so the fixture loads a month
/// and then puts the page into the failed state.
class _PageErrorMonth extends StatefulWidget {
  const _PageErrorMonth();

  @override
  State<_PageErrorMonth> createState() => _PageErrorMonthState();
}

class _PageErrorMonthState extends State<_PageErrorMonth> {
  @override
  void initState() {
    super.initState();
    final controller = sharedControllerSync(
      scenario: SharedScenario.trendEmpty,
      period: TrendPeriod.month,
    );
    Future(() async {
      await controller.load();
      controller.status.value = LoadStatus.failed;
    });
  }

  @override
  Widget build(BuildContext context) => const TrendsView();
}
