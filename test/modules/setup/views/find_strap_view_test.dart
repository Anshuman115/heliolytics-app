// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/services/strap/link/band_scanner.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/setup/controllers/find_strap_controller.dart';
import 'package:heliolytics/modules/setup/views/find_strap_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../support/getx_test_helpers.dart';
import '../support/setup_test_services.dart';

List<ScanDevice> get _devices => const [
  ScanDevice(
    id: 'AA:BB:CC:DD:A3:F2',
    name: 'Helio Strap ..A3F2',
    rssi: -48,
    isStrap: true,
    near: true,
  ),
  ScanDevice(
    id: 'AA:BB:CC:DD:EE:02',
    name: 'Mi Band 7',
    rssi: -82,
    isStrap: false,
    near: false,
  ),
  ScanDevice(
    id: 'AA:BB:CC:DD:EE:04',
    name: 'Galaxy Watch',
    rssi: -91,
    isStrap: false,
    near: false,
  ),
];

void main() {
  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue('');
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(const UserProfile());
  });

  SetupTestServices start() {
    final services = SetupTestServices()..wireScanRow();
    addTearDown(() async {
      await services.dispose();
      resetGetx();
    });
    return services;
  }

  testWidgets('scanning: the rings ripple outward between frames', (
    tester,
  ) async {
    final services = start();
    final controller = services.stagedFindStrap();
    controller.state.value = FindStrapState.scanning;
    await _pump(tester, controller, animations: true);

    final first = _ringSizes(tester);
    await tester.pump(const Duration(milliseconds: 300));
    final second = _ringSizes(tester);

    expect(first, hasLength(3));
    expect(second, hasLength(3));
    expect(second, isNot(first));
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('scanning with animations disabled keeps the OpenPencil rings', (
    tester,
  ) async {
    final services = start();
    final controller = services.stagedFindStrap();
    controller.state.value = FindStrapState.scanning;
    await _pump(tester, controller);

    final first = _ringSizes(tester);
    await tester.pump(const Duration(milliseconds: 300));

    expect(first, [112, 143, 167]);
    expect(_ringSizes(tester), first);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('only a strap can be picked, and the others say so', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final controller = start().stagedFindStrap();
    controller.devices.assignAll(_devices);
    controller.state.value = FindStrapState.results;
    await _pump(tester, controller);

    expect(
      tester.getSemantics(find.text('Helio Strap ..A3F2')),
      isSemantics(isButton: true, isEnabled: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.text('Mi Band 7')),
      isSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
      ),
    );
    semantics.dispose();
  });

  testWidgets('none found: the rings stay still', (tester) async {
    final services = start();
    final controller = services.stagedFindStrap();
    controller.state.value = FindStrapState.noneFound;
    await _pump(tester, controller, animations: true);

    final first = _ringSizes(tester);
    await tester.pump(const Duration(milliseconds: 300));

    expect(first, [99, 126, 147]);
    expect(_ringSizes(tester), first);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the ripple stops when the scan ends', (tester) async {
    final services = start();
    final controller = services.stagedFindStrap();
    controller.state.value = FindStrapState.scanning;
    await _pump(tester, controller, animations: true);
    expect(tester.hasRunningAnimations, isTrue);

    controller.state.value = FindStrapState.results;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('scanning: shows the hero and the disabled CTA', (tester) async {
    final services = start();
    final controller = services.stagedFindStrap();
    controller.state.value = FindStrapState.scanning;
    await _pump(tester, controller);

    expect(find.text('STEP 6 OF 7'), findsOneWidget);
    expect(find.text('Finding'), findsOneWidget);
    expect(find.text('your strap'), findsOneWidget);
    expect(find.text('Bluetooth on · searching'), findsOneWidget);
    expect(find.text('keep it close'), findsOneWidget);
    expect(find.text('Scanning…'), findsOneWidget);
    expect(find.byIcon(TdIcons.watch), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('scanning again: keeps the old list under the skeleton', (
    tester,
  ) async {
    final services = start();
    final controller = services.stagedFindStrap();
    controller.state.value = FindStrapState.scanningAgain;
    controller.devices.assignAll(_devices);
    await _pump(tester, controller);

    expect(find.text('Scanning'), findsOneWidget);
    expect(find.text('again'), findsOneWidget);
    expect(find.text('Looking once more…'), findsOneWidget);
    expect(find.text('Helio Strap ..A3F2'), findsOneWidget);
    expect(find.text('-48 dBm'), findsOneWidget);
    expect(find.text('Scanning…'), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('results: lists straps and strangers and offers Connect', (
    tester,
  ) async {
    final services = start();
    final controller = services.stagedFindStrap();
    controller.state.value = FindStrapState.results;
    controller.devices.assignAll(_devices);
    await _pump(tester, controller);

    expect(find.text('Pick your'), findsOneWidget);
    expect(find.text('strap'), findsOneWidget);
    expect(find.text('One strap, two strangers.'), findsOneWidget);
    expect(find.text('Helio Strap ..A3F2'), findsOneWidget);
    expect(find.text('Mi Band 7'), findsOneWidget);
    expect(find.text('Galaxy Watch'), findsOneWidget);
    expect(find.text('STRAP'), findsOneWidget);
    expect(find.text('Near'), findsOneWidget);
    expect(find.text('Far'), findsNWidgets(2));
    expect(find.text('that\'s the one'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('Helio straps only.'), findsNothing);
    expect(find.text('Scan again'), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  testWidgets(
    'results: Scan again rescans once; taps while it runs are ignored',
    (tester) async {
      final services = start();
      final controller = services.findStrapController();
      await _pump(tester, controller);
      services.hits.add(const [
        BandScanHit(
          id: 'AA:BB:CC:DD:A3:F2',
          name: 'Helio Strap ..A3F2',
          rssi: -48,
        ),
      ]);
      await tester.pump();
      services.endScan();
      await tester.pumpAndSettle();
      expect(controller.state.value, FindStrapState.results);
      verify(
        () => services.band.startScan(window: any(named: 'window')),
      ).called(1);

      await tester.tap(find.text('Scan again'));
      await tester.pump();
      expect(controller.state.value, FindStrapState.scanningAgain);
      expect(find.text('Scanning…'), findsOneWidget);
      expect(find.text('Scan again'), findsNothing);
      verify(
        () => services.band.startScan(window: any(named: 'window')),
      ).called(1);

      // A second request while the window is open starts nothing.
      await controller.scan();
      verifyNever(() => services.band.startScan(window: any(named: 'window')));
    },
  );

  testWidgets('a room full of devices keeps Connect on the screen', (
    tester,
  ) async {
    final services = start();
    final controller = services.stagedFindStrap();
    controller.devices.assignAll([
      _devices.first,
      for (var i = 0; i < 9; i++)
        ScanDevice(
          id: 'AA:BB:CC:DD:EE:1$i',
          name: 'Stranger $i',
          rssi: -60 - i,
          isStrap: false,
          near: false,
        ),
    ]);
    controller.choose(controller.devices.first);
    controller.state.value = FindStrapState.results;
    await _pump(tester, controller);

    expect(find.text('One strap, nine strangers.'), findsOneWidget);
    expect(find.text('Helio Strap ..A3F2'), findsOneWidget);
    expect(find.text('Stranger 2'), findsOneWidget);
    expect(find.text('Stranger 3'), findsNothing);
    expect(
      tester.getBottomLeft(find.text('Scan again')).dy,
      lessThan(tester.view.physicalSize.height / tester.view.devicePixelRatio),
    );
  });

  testWidgets('scan failed: says the radio comes first', (tester) async {
    final services = start();
    final controller = services.stagedFindStrap();
    controller.state.value = FindStrapState.scanFailed;
    await _pump(tester, controller);

    expect(find.text('Scan'), findsOneWidget);
    expect(find.text('failed'), findsOneWidget);
    expect(find.text('Scan failed'), findsOneWidget);
    expect(find.text('Turn Bluetooth on, then retry.'), findsOneWidget);
    expect(find.text('Unavailable'), findsOneWidget);
    expect(find.text('Radio is off or busy.'), findsOneWidget);
    expect(find.text('radio first, scan second'), findsOneWidget);
    expect(find.byIcon(TdIcons.circleAlert), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  testWidgets('a tapped strap row is the one Connect takes', (tester) async {
    final services = start();
    final controller = services.stagedFindStrap();
    controller.devices.assignAll([
      ..._devices,
      const ScanDevice(
        id: 'AA:BB:CC:DD:00:01',
        name: 'Helio Strap ..0001',
        rssi: -70,
        isStrap: true,
        near: false,
      ),
    ]);
    controller.state.value = FindStrapState.results;
    await _pump(tester, controller);

    expect(find.text('Two straps, two strangers.'), findsOneWidget);
    expect(controller.strap!.id, 'AA:BB:CC:DD:A3:F2');

    await tester.tap(find.text('Helio Strap ..0001'));
    await tester.pumpAndSettle();

    expect(controller.strap!.id, 'AA:BB:CC:DD:00:01');
  });

  testWidgets('a finished scan lists the strap and Connect saves it', (
    tester,
  ) async {
    final services = start();
    final controller = services.findStrapController();
    await _pump(tester, controller);

    services.hits.add([
      const BandScanHit(
        id: 'AA:BB:CC:DD:A3:F2',
        name: 'Helio Strap ..A3F2',
        rssi: -48,
      ),
    ]);
    await tester.pump();
    services.endScan();
    await tester.pumpAndSettle();

    expect(find.text('Pick your'), findsOneWidget);
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();

    verify(
      () => services.band.pairWith(
        'AA:BB:CC:DD:A3:F2',
        name: 'Helio Strap ..A3F2',
      ),
    ).called(1);
    expect(Get.currentRoute, Routes.setupConnect);
    expect(find.text('connect step'), findsOneWidget);
  });

  testWidgets('a strap the phone cannot save says so', (tester) async {
    final services = start();
    when(
      () => services.band.pairWith(any(), name: any(named: 'name')),
    ).thenThrow(StateError('full'));
    final controller = services.stagedFindStrap();
    controller.devices.assignAll(_devices);
    controller.state.value = FindStrapState.results;
    await _pump(tester, controller);

    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't save the strap"), findsOneWidget);
  });
}

/// The sizes of the ripple rings: circles with a border, around the disc.
List<double> _ringSizes(WidgetTester tester) => [
  for (final element in find.byType(Container).evaluate())
    if ((element.widget as Container).decoration case final BoxDecoration d
        when d.shape == BoxShape.circle && d.border != null)
      tester.getSize(find.byWidget(element.widget)).width,
];

Future<void> _pump(
  WidgetTester tester,
  FindStrapController controller, {
  bool animations = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
  Get.put(controller);
  await tester.pumpWidget(
    GetMaterialApp(
      theme: tdTheme(TdMode.light, TdDayState.on),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: !animations),
        child: child!,
      ),
      home: const FindStrapView(),
      getPages: [
        GetPage(
          name: Routes.setupConnect,
          page: () => const Text('connect step'),
        ),
      ],
    ),
  );
  if (animations) {
    await tester.pump();
  } else {
    await tester.pumpAndSettle();
  }
}
