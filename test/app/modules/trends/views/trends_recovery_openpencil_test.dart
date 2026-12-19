// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/year_trend.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../core/support/screen_harness.dart';
import 'trends_recovery_fixtures.dart';

void main() {
  screenCaptureTests('trends/trends-recovery', {
    'day-view': () => _view(TrendPeriod.day),
    'w-view': () => _view(TrendPeriod.week),
    'm-view': () => _view(TrendPeriod.month),
    'roomier-cards': () => _view(TrendPeriod.month),
    '6m-view': () => _view(TrendPeriod.sixMonths),
    '00-y-view': () => _view(TrendPeriod.year),
    '01-sparse-year': () => _view(TrendPeriod.year, sparse: true),
    '02-loading': () => _view(TrendPeriod.year, pending: Completer()),
    '03-failed': () => _view(TrendPeriod.year, error: StateError('down')),
    '04-offline': () => _view(
      TrendPeriod.year,
      connectivity: ConnectivityState()
        // 09:02 IST, whatever the test machine zone is.
        ..markSavedCopy(DateTime.utc(2026, 11, 30, 3, 32)),
    ),
  });
}

Widget _view(
  TrendPeriod period, {
  bool sparse = false,
  Object? error,
  Completer<YearTrendSummary>? pending,
  ConnectivityState? connectivity,
}) {
  recoveryController(
    period,
    sparse: sparse,
    yearError: error,
    yearPending: pending,
    connectivity: connectivity,
  );
  return const TrendsView();
}
