// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/strap_hr_alerts.dart';
import 'package:heliolytics/app/modules/strap_hr_alerts/controllers/strap_hr_alerts_controller.dart';
import 'package:heliolytics/app/modules/strap_hr_alerts/views/strap_hr_alerts_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../strap_hr_alerts_test_support.dart';

final Map<String, StrapHrAlertsController> _controllers = {};
final Map<String, HrAlertsFixture> _fixtures = {};

Widget _screen(String stem, HrAlertsFixture fixture) {
  _controllers[stem] = fixture.put();
  _fixtures[stem] = fixture;
  return const StrapHrAlertsView();
}

/// Two days before the fixture clock, for the offline banner's read age.
DateTime get _twoDaysAgo => hrAlertsNow.subtract(const Duration(days: 2));

Future<void> _beforeCapture(WidgetTester tester, String stem) async {
  final controller = _controllers[stem];
  if (controller == null) return;
  switch (stem) {
    case '01-measuring-interval':
      controller.openInterval();
    case '03-saved':
      controller.saved.value = true;
    case '09-strap-offline':
      controller.lastReadAt.value = _twoDaysAgo;
    case '07-saving':
      controller.saving.value = true;
    case '08-save-failed':
      controller.saveFailed.value = true;
    case '11-af-on':
      _fixtures[stem]!.afMonitoring.enabled.value = true;
    case '12-af-sending':
      _fixtures[stem]!.afMonitoring.enabled.value = true;
      controller.afSending.value = true;
    case '13-af-failed':
      controller.afFailed.value = true;
    default:
      break;
  }
  await tester.pumpAndSettle();
}

Widget _savingScreen(String stem, HrAlertsFixture fixture) {
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: _screen(stem, fixture),
    ),
  );
}

void main() {
  screenCaptureTests(
    'strap/heart-rate-alerts',
    {
      '00-thresholds': () => _screen('00-thresholds', HrAlertsFixture()),
      '01-measuring-interval': () =>
          _screen('01-measuring-interval', HrAlertsFixture()),
      '02-off': () => _screen(
        '02-off',
        HrAlertsFixture(
          settingsValue: hrAlertsSettings.copyWith(lowBpm: 0, highBpm: 0),
        ),
      ),
      '03-saved': () => _screen('03-saved', HrAlertsFixture()),
      '04-interval-too-sparse': () => _screen(
        '04-interval-too-sparse',
        HrAlertsFixture(
          settingsValue: hrAlertsSettings.copyWith(
            measuringInterval: HrMeasuringInterval.every10Min,
          ),
        ),
      ),
      '05-reading': () {
        final fixture = HrAlertsFixture()
          ..fetchCompleter = Completer<StrapHrAlerts>();
        return _screen('05-reading', fixture);
      },
      '06-read-failed': () => _screen(
        '06-read-failed',
        HrAlertsFixture(readError: StateError('read')),
      ),
      '07-saving': () => _savingScreen('07-saving', HrAlertsFixture()),
      '08-save-failed': () => _screen('08-save-failed', HrAlertsFixture()),
      '09-strap-offline': () =>
          _screen('09-strap-offline', HrAlertsFixture(bandState: unlinked)),
      '10-af-off': () => _screen('10-af-off', HrAlertsFixture()),
      '11-af-on': () => _screen('11-af-on', HrAlertsFixture()),
      '12-af-sending': () => _savingScreen('12-af-sending', HrAlertsFixture()),
      '13-af-failed': () => _screen('13-af-failed', HrAlertsFixture()),
    },
    beforeCapture: _beforeCapture,
    dayState: TdDayState.on,
  );
}
