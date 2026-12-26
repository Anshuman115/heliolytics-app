// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/utils/error_messages.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/strap/views/strap_copy.dart';
import 'package:heliolytics/modules/strap/views/strap_view.dart';

import '../../../support/large_text.dart';
import '../../../support/test_server.dart';
import '../../sync_kinds/sync_kinds_test_support.dart';
import '../strap_test_support.dart';

Widget _page({
  BandSessionSnapshot band = linked,
  SyncRunSnapshot run = const SyncRunSnapshot(),
  StrapHealthConfigState? health,
  SyncKindsSnapshot? kinds,
  bool pending = false,
  bool keyRejected = false,
  bool signedOut = false,
  bool sharing = false,
  int? battery = 100,
}) {
  final fixture = StrapFixture(
    bandState: band,
    runState: run,
    healthState: health ?? healthReady(reported: 85, choice: 85),
    kindsState: kinds,
    initialBattery: battery,
    initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
    initialHasPendingUpload: pending,
    initialAutomaticConnectBlocked: keyRejected,
  );
  if (signedOut) fixture.server.expire(testToken);
  if (sharing) {
    fixture.readings[StrapHealthSetting.broadcast] = const StrapHealthOn();
  }
  fixture.put();
  return const StrapView();
}

final Map<String, Widget Function()> strapPages = {
  'connected': _page,
  'loading-settings': () =>
      _page(health: healthPhase(StrapHealthConfigPhase.loading)),
  'syncing': () => _page(run: running(progress: 61)),
  'kinds-done': () => _page(
    run: stopped(const SyncAccepted()),
    kinds: kindsWith(done: SyncKind.values),
  ),
  'waiting-disconnected': () => _page(
    band: unlinked,
    run: stopped(const SyncFailed(noInternetMessage, hasPendingUpload: true)),
    kinds: kindsWith(done: SyncKind.values),
    pending: true,
  ),
  'upload-failed-busy': () => _page(
    run: stopped(
      const SyncFailed(
        'busy',
        hasPendingUpload: true,
        failureType: ApiFailureType.serverBusy,
      ),
    ),
    pending: true,
  ),
  'signed-out': () => _page(band: unlinked, pending: true, signedOut: true),
  'key-rejected': () => _page(band: unlinked, keyRejected: true),
  'out-of-range': () => _page(band: unreachableBand),
};

/// Whether the only [text] on the page fits its line: no word is broken.
void _expectWhole(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
  expect(
    paragraph.getMinIntrinsicWidth(double.infinity),
    lessThanOrEqualTo(paragraph.size.width + 0.01),
    reason: text,
  );
}

void main() {
  largeTextTests(strapPages);

  testWidgets('doubled text keeps words whole and the choices in one row', (
    tester,
  ) async {
    await pumpAtTextScale(tester, _page(), width: 320, scale: 2);
    _expectWhole(tester, StrapCopy.upload);
    _expectWhole(tester, StrapCopy.scan);
    _expectWhole(tester, StrapCopy.thresholdChoice(0));
    expect(
      tester.getCenter(find.text(StrapCopy.thresholdChoice(90))).dy,
      tester.getCenter(find.text(StrapCopy.thresholdChoice(0))).dy,
    );
  });
}
