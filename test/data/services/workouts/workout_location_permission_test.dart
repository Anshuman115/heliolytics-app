import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:heliolytics/data/services/workouts/workout_location_permission.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const geolocator = MethodChannel('flutter.baseflow.com/geolocator');
  const permissions = MethodChannel(
    'flutter.baseflow.com/permissions/methods',
  );
  final calls = <String>[];
  var serviceOn = true;

  void answer(MethodChannel channel, Object? Function(MethodCall) reply) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          return reply(call);
        });
  }

  setUp(() {
    calls.clear();
    serviceOn = true;
    answer(
      geolocator,
      (call) =>
          call.method == 'isLocationServiceEnabled' ? serviceOn : true,
    );
    answer(
      permissions,
      (call) => call.method == 'requestPermissions'
          ? {
              Permission.locationWhenInUse.value:
                  PermissionStatus.permanentlyDenied.index,
            }
          : true,
    );
  });

  const permission = PlatformWorkoutLocationPermission();

  test('Turn on opens the app settings after a refusal for good', () async {
    expect(await permission.turnOn(), isFalse);
    expect(calls, contains('openAppSettings'));
  });

  test('Turn on opens Location settings while Location is off', () async {
    serviceOn = false;

    expect(await permission.turnOn(), isFalse);
    expect(calls, contains('openLocationSettings'));
    expect(calls, isNot(contains('requestPermissions')));
  });
}
