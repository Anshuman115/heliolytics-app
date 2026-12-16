// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/band_alerts_config.dart';
import 'package:heliolytics/app/data/models/band_alerts_readiness.dart';
import 'package:heliolytics/app/data/models/band_alerts_runtime.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/band_alerts/views/allowed_apps_view.dart';
import 'package:heliolytics/app/modules/band_alerts/views/band_alerts_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../band_alerts_test_support.dart';

const _whatsapp = 'com.whatsapp';
const _telegram = 'org.telegram.messenger';
const _slack = 'com.Slack';

Widget _alerts(BandAlertsFixture fixture) {
  fixture.put();
  return const BandAlertsView();
}

Widget _apps(BandAlertsFixture fixture) {
  fixture.put();
  return const AllowedAppsView();
}

BandAlertsFixture _twoApps({
  bool enabled = false,
  BandAlertsRuntime runtime = BandAlertsRuntime.off,
  BandAlertsReadiness readiness = readyGates,
  BandSessionSnapshot link = const BandSessionSnapshot(),
}) => BandAlertsFixture(
  alerts: stateWith(
    config: BandAlertsConfig(
      enabled: enabled,
      allowedPackages: const {_whatsapp, _telegram},
    ),
    readiness: readiness,
    runtime: runtime,
  ),
  link: link,
);

void main() {
  screenCaptureTests('strap/y3-band-alerts', {
    '00-bootstrapping': () =>
        _alerts(BandAlertsFixture(alerts: stateWith(isLoading: true))),
    '01-off-setup-required': () => _alerts(
      BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(
            allowedPackages: {_whatsapp, _telegram},
          ),
          readiness: const BandAlertsReadiness(phoneStateGranted: true),
        ),
      ),
    ),
    '02-off-ready': () => _alerts(_twoApps()),
    '03-on-connected': () =>
        _alerts(_twoApps(enabled: true, runtime: BandAlertsRuntime.forwarding)),
    '04-on-connecting': () => _alerts(
      _twoApps(
        enabled: true,
        runtime: BandAlertsRuntime.waitingForStrap,
        link: const BandSessionSnapshot(linkState: BandLinkState.connecting),
      ),
    ),
    '05-disconnected': () => _alerts(
      _twoApps(enabled: true, runtime: BandAlertsRuntime.waitingForStrap),
    ),
    '06-enable-blocked': () => _alerts(
      BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(
            allowedPackages: {_whatsapp, _telegram, _slack},
          ),
          readiness: oneGateMissing,
        ),
      ),
    ),
    '07-calls-only': () => _alerts(
      BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(enabled: true, callsOnly: true),
          runtime: BandAlertsRuntime.forwarding,
        ),
      ),
    ),
    '08-forward-off-no-apps': () => _alerts(
      BandAlertsFixture(
        alerts: stateWith(config: const BandAlertsConfig(forwardCalls: false)),
      ),
    ),
  });

  screenCaptureTests('strap/y4-allowed-apps', {
    '00-none': () => _apps(
      BandAlertsFixture(
        alerts: stateWith(config: const BandAlertsConfig(forwardCalls: false)),
      ),
    ),
    '01-some': () => _apps(
      BandAlertsFixture(
        alerts: stateWith(
          config: const BandAlertsConfig(
            allowedPackages: {_whatsapp, _telegram, _slack},
          ),
        ),
      ),
    ),
    '02-all-8': () => _apps(
      BandAlertsFixture(
        alerts: stateWith(
          config: BandAlertsConfig(
            allowedPackages: bandAlertsSuggestedApps.keys.toSet(),
          ),
        ),
      ),
    ),
  });
}
