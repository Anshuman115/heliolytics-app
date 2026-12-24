import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/band_alerts_config.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_permissions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a permission Android will not ask for opens app settings', () async {
    const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
    final calls = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'checkPermissionStatus' => 0,
        'requestPermissions' => {
          for (final id in (call.arguments as List).cast<int>()) id: 4,
        },
        _ => true,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await BandAlertsPermissions().requestFor(const BandAlertsConfig());

    expect(calls.last, 'openAppSettings');
  });
}
