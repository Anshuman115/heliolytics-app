import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/services/workouts/route_location_storage.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/modules/workouts/views/route_location_prompt.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../support/memory_settings.dart';

void main() {
  const geolocator = MethodChannel('flutter.baseflow.com/geolocator');
  const permissions = MethodChannel(
    'flutter.baseflow.com/permissions/methods',
  );
  final calls = <String>[];
  var status = PermissionStatus.denied;

  tearDown(resetGetx);
  setUp(() => Get.put(RouteLocationStorage(testSettings)));

  Future<void> pump(WidgetTester tester) async {
    calls.clear();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(geolocator, (call) async => true);
    messenger.setMockMethodCallHandler(permissions, (call) async {
      calls.add(call.method);
      return call.method == 'requestPermissions'
          ? {
              Permission.locationWhenInUse.value:
                  PermissionStatus.granted.index,
            }
          : status.index;
    });
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const SizedBox(),
      ),
    );
  }

  testWidgets('Not now leaves Android’s prompt unopened', (tester) async {
    status = PermissionStatus.denied;
    await pump(tester);

    final turnOn = turnOnRouteLocation();
    await tester.pumpAndSettle();
    expect(find.text(ReadyCopy.locationReason), findsOneWidget);
    await tester.tap(find.text(ReadyCopy.locationNotNow));
    await tester.pumpAndSettle();

    expect(await turnOn, isFalse);
    expect(calls, isNot(contains('requestPermissions')));

    await askForRouteLocation();
    await tester.pumpAndSettle();
    expect(find.text(ReadyCopy.locationReason), findsNothing);
  });

  testWidgets('Continue asks Android after the reason', (tester) async {
    status = PermissionStatus.denied;
    await pump(tester);

    final asked = askForRouteLocation();
    await tester.pumpAndSettle();
    await tester.tap(find.text(ReadyCopy.locationContinue));
    await tester.pumpAndSettle();
    await asked;

    expect(calls, contains('requestPermissions'));
  });

  testWidgets('with location already allowed nothing is asked', (tester) async {
    status = PermissionStatus.granted;
    await pump(tester);

    await askForRouteLocation();
    await tester.pumpAndSettle();

    expect(find.text(ReadyCopy.locationReason), findsNothing);
    expect(calls, isNot(contains('requestPermissions')));
  });
}
