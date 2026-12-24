import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/data/services/storage/upload_preferences_storage.dart';
import 'package:heliolytics/data/services/sync/upload_network_gate.dart';

import '../../../support/memory_settings.dart';

void main() {
  late UploadPreferencesStorage preferences;
  late List<ConnectivityResult> now;
  late UploadNetworkGate gate;

  setUp(() async {
    preferences = UploadPreferencesStorage(await openMemorySettings());
    preferences.wifiOnly.value = true;
    now = [ConnectivityResult.mobile];
    gate = UploadNetworkGate(
      preferences: preferences,
      check: () async => now,
      changes: const Stream.empty(),
    );
  });

  test('Wi-Fi only on mobile data holds', () async {
    expect(await gate.wifiOnlyHolds(), isTrue);
    expect(await gate.automaticHold(), UploadHold.waitingForWifi);
    expect(gate.connection.value, UploadConnection.mobile);
  });

  test('Wi-Fi or Ethernet, even beside mobile data, does not hold', () async {
    for (final results in [
      [ConnectivityResult.wifi],
      [ConnectivityResult.ethernet],
      [ConnectivityResult.mobile, ConnectivityResult.wifi],
    ]) {
      now = results;
      expect(await gate.automaticHold(), isNull, reason: '$results');
    }
  });

  test('no connection is the offline case, not a Wi-Fi hold', () async {
    now = [ConnectivityResult.none];

    expect(await gate.automaticHold(), isNull);
    expect(gate.connection.value, isNull);
  });

  test('offline only when the phone reports no connection at all', () async {
    now = [ConnectivityResult.none];
    expect(await gate.isOffline(), isTrue);
    expect(gate.offline, isTrue);

    for (final results in [
      [ConnectivityResult.wifi],
      [ConnectivityResult.mobile],
      [ConnectivityResult.vpn],
    ]) {
      now = results;
      expect(await gate.isOffline(), isFalse, reason: '$results');
    }
  });

  test('with Wi-Fi only off mobile data does not hold', () async {
    preferences.wifiOnly.value = false;

    expect(await gate.wifiOnlyHolds(), isFalse);
    expect(await gate.automaticHold(), isNull);
  });

  test(
    'upload after sync off holds an automatic upload on Wi-Fi only',
    () async {
      now = [ConnectivityResult.wifi];
      preferences.afterSync.value = false;

      expect(await gate.automaticHold(), UploadHold.afterSyncOff);
      expect(await gate.wifiOnlyHolds(), isFalse);
    },
  );

  test('a connection change updates the reading the page shows', () async {
    final changes = StreamController<List<ConnectivityResult>>();
    final live = UploadNetworkGate(
      preferences: preferences,
      check: () async => now,
      changes: changes.stream,
    );
    Get.put(live);
    addTearDown(Get.reset);

    changes.add([ConnectivityResult.wifi]);
    await pumpEventQueue();
    expect(live.connection.value, UploadConnection.wifi);

    changes.add([ConnectivityResult.mobile]);
    await pumpEventQueue();
    expect(live.connection.value, UploadConnection.mobile);
    await changes.close();
  });
}
