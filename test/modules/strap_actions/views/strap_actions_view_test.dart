// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/data/services/strap/actions/strap_restart_service.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/strap/actions/strap_background_link_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/strap_actions/controllers/strap_actions_controller.dart';
import 'package:heliolytics/modules/strap_actions/views/strap_actions_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../strap_actions_test_support.dart';

final DateTime _twelveMinutesAgo = actionsNow.subtract(
  const Duration(minutes: 12),
);

Future<StrapActionsController> _pump(
  WidgetTester tester,
  StrapActionsFixture fixture, {
  TdMode mode = TdMode.light,
  void Function(StrapActionsController controller)? before,
}) async {
  final controller = fixture.put();
  before?.call(controller);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const StrapActionsView()),
      ),
      getPages: [
        GetPage<void>(
          name: Routes.strapBattery,
          page: () => const Text('battery page'),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

StrapActionsFixture _fixture({
  BandSessionSnapshot band = linked,
  BandConnectPhase? phase,
  BackgroundLinkState link = BackgroundLinkState.linked,
  DateTime? lastSyncAt,
}) => StrapActionsFixture(
  bandState: band,
  phase: phase,
  backgroundState: link,
  initialLastSyncAt: lastSyncAt ?? _twelveMinutesAgo,
);

Finder _button(String label) => find.widgetWithText(TdButton, label);

void main() {
  setUpAll(() async {
    await loadOpenPencilFonts();
    registerFallbackValue(BandSessionOp.none);
  });
  tearDown(resetGetx);

  group('states', () {
    testWidgets('manage shows the strap, the link switch and three rows', (
      tester,
    ) async {
      await _pump(tester, _fixture());
      expect(find.text('Manage strap'), findsOneWidget);
      expect(find.text('HELIO ..A3F2'), findsOneWidget);
      expect(find.text('MANAGE'), findsOneWidget);
      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('Synced 12m ago \u00b7 84%'), findsOneWidget);
      expect(find.text('Background link'), findsOneWidget);
      expect(find.text('Linked \u00b7 stays on when closed'), findsOneWidget);
      expect(find.text('Disconnect'), findsOneWidget);
      expect(find.text('Pause sync for now'), findsOneWidget);
      expect(find.text('Restart strap'), findsOneWidget);
      expect(find.text('Forget this strap'), findsOneWidget);
      expect(find.text('Removes its key from this phone'), findsOneWidget);
      expect(find.text('Forget keeps your health data.'), findsOneWidget);
    });

    testWidgets('the restart row says so when the strap lacks the key', (
      tester,
    ) async {
      await _pump(tester, StrapActionsFixture(restartReportsKey: false));
      expect(find.text('Restart strap'), findsOneWidget);
      expect(find.text('Not supported by this strap'), findsOneWidget);
    });

    testWidgets('the restart row is dead until the strap reports the key', (
      tester,
    ) async {
      final fixture = StrapActionsFixture(restartReportsKey: false);
      final controller = await _pump(tester, fixture);
      await tester.tap(find.text('Restart strap'));
      await tester.pump();
      expect(controller.dialog.value, isNull);
    });

    testWidgets('the disconnect confirm asks before pausing sync', (
      tester,
    ) async {
      await _pump(
        tester,
        _fixture(),
        before: (controller) => controller.openDisconnectConfirm(),
      );
      expect(find.text('Disconnect strap?'), findsOneWidget);
      expect(find.text('Sync pauses until you reconnect.'), findsOneWidget);
      expect(_button('Cancel'), findsOneWidget);
      expect(_button('Disconnect'), findsOneWidget);
    });

    testWidgets('the restart confirm warns a running sync stops', (
      tester,
    ) async {
      await _pump(
        tester,
        _fixture(),
        before: (controller) => controller.openRestartConfirm(),
      );
      expect(find.text('Restart strap?'), findsOneWidget);
      expect(
        find.text('A running sync stops. The strap reconnects by itself.'),
        findsOneWidget,
      );
      expect(_button('Restart'), findsOneWidget);
    });

    testWidgets('the forget confirm says the health data stays', (
      tester,
    ) async {
      await _pump(
        tester,
        _fixture(),
        before: (controller) => controller.openForgetConfirm(),
      );
      expect(find.text('Forget this strap?'), findsOneWidget);
      expect(
        find.text('Its key leaves this phone. Your health data stays.'),
        findsOneWidget,
      );
      expect(_button('Forget'), findsOneWidget);
    });

    testWidgets('reconnecting shows the word and a Cancel button', (
      tester,
    ) async {
      await _pump(
        tester,
        _fixture(
          band: const BandSessionSnapshot(linkState: BandLinkState.connecting),
        ),
      );
      expect(find.text('Reconnecting'), findsOneWidget);
      expect(find.textContaining('Try '), findsNothing);
      expect(_button('Cancel'), findsOneWidget);
      expect(find.text('Linked \u00b7 stays on when closed'), findsNothing);
    });

    testWidgets('background connection offers to link the strap', (
      tester,
    ) async {
      await _pump(tester, _fixture(link: BackgroundLinkState.notLinked));
      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('Not linked'), findsOneWidget);
      expect(find.text('Stays linked when the app closes.'), findsOneWidget);
      expect(_button('Link strap'), findsOneWidget);
      expect(find.text('Battery settings'), findsOneWidget);
      expect(find.text('Forget keeps your health data.'), findsNothing);
    });

    testWidgets('strap not connected shows the banner and Connect', (
      tester,
    ) async {
      await _pump(
        tester,
        _fixture(
          band: unlinked,
          lastSyncAt: actionsNow.subtract(const Duration(days: 2)),
        ),
      );
      expect(find.text('Strap out of range'), findsOneWidget);
      expect(find.text('Move close, then connect.'), findsOneWidget);
      expect(find.text('Disconnected'), findsOneWidget);
      expect(find.text('Last synced 2d ago'), findsOneWidget);
      expect(find.text('Linked \u00b7 waiting for strap'), findsOneWidget);
      expect(_button('Connect'), findsOneWidget);
    });

    testWidgets('the rows are off while a restarted strap comes back', (
      tester,
    ) async {
      final controller = await _pump(tester, _fixture());
      // The link stays up for a few seconds after the strap accepted.
      controller.restartReconnecting.value = true;
      await tester.pump();
      await tester.tap(find.text('Restart strap'));
      await tester.pump();
      expect(find.text('Restart strap?'), findsNothing);
    });

    testWidgets('after Disconnect the banner does not blame the range', (
      tester,
    ) async {
      final controller = await _pump(tester, _fixture());
      await controller.disconnect();
      await tester.pump();
      expect(find.text('Disconnected'), findsOneWidget);
      expect(find.text('Sync is paused'), findsOneWidget);
      expect(find.text('Connect to start it again.'), findsOneWidget);
      expect(find.text('Strap out of range'), findsNothing);
    });

    testWidgets('restarting shows the toast', (tester) async {
      final controller = await _pump(tester, _fixture());
      controller.restarting.value = true;
      await tester.pump();
      expect(find.text('Restarting'), findsOneWidget);
      expect(find.text('Restarting the strap'), findsOneWidget);
    });

    testWidgets('restart failed shows the toast over the normal page', (
      tester,
    ) async {
      final controller = await _pump(tester, _fixture());
      controller.restartFailed.value = true;
      await tester.pump();
      expect(find.text("Couldn't restart strap"), findsOneWidget);
      expect(find.text('Connected'), findsOneWidget);
    });

    testWidgets('an unknown restart outcome offers a refresh', (tester) async {
      final controller = await _pump(tester, _fixture());
      controller.restartOutcomeUnknown.value = true;
      controller.restartFailed.value = true;
      await tester.pump();
      expect(find.text('Restart outcome unknown'), findsOneWidget);

      await tester.tap(_button('Refresh'));
      await tester.pumpAndSettle();
      expect(controller.restartFailed.value, isFalse);
      expect(controller.restartOutcomeUnknown.value, isFalse);
    });

    testWidgets('a phone without the link says so and offers the battery '
        'settings', (tester) async {
      await _pump(tester, _fixture(link: BackgroundLinkState.unavailable));
      expect(find.text('Not available on this phone'), findsOneWidget);
      expect(find.text("Phone can't keep the link"), findsOneWidget);
      expect(find.text('Battery settings'), findsOneWidget);
      expect(find.text('Disconnect'), findsOneWidget);
    });

    testWidgets('a declined prompt shows Declined with both ways on', (
      tester,
    ) async {
      await _pump(tester, _fixture(link: BackgroundLinkState.declined));
      expect(find.text('Declined'), findsOneWidget);
      expect(_button('Link strap'), findsOneWidget);
      expect(find.text('Battery settings'), findsOneWidget);
    });

    testWidgets('a declined link keeps the battery settings while the strap '
        'is away', (tester) async {
      await _pump(
        tester,
        _fixture(band: unlinked, link: BackgroundLinkState.declined),
      );
      expect(find.text('Declined'), findsOneWidget);
      expect(find.text('Battery settings'), findsOneWidget);
    });

    testWidgets('dark mode builds every frame', (tester) async {
      await _pump(tester, _fixture(), mode: TdMode.dark);
      expect(find.text('Connected'), findsOneWidget);
    });
  });

  group('rows and buttons', () {
    testWidgets('the rows open their confirm dialogs', (tester) async {
      final controller = await _pump(tester, _fixture());
      await tester.tap(find.text('Disconnect'));
      await tester.pump();
      expect(controller.dialog.value, StrapActionsPageState.disconnectConfirm);
      controller.closeDialog();
      await tester.pump();
      await tester.tap(find.text('Restart strap'));
      await tester.pump();
      expect(controller.dialog.value, StrapActionsPageState.restartConfirm);
      controller.closeDialog();
      await tester.pump();
      await tester.tap(find.text('Forget this strap'));
      await tester.pump();
      expect(controller.dialog.value, StrapActionsPageState.forgetConfirm);
    });

    testWidgets('Disconnect and Restart do nothing while not connected', (
      tester,
    ) async {
      final controller = await _pump(tester, _fixture(band: unlinked));
      await tester.tap(find.text('Disconnect'));
      await tester.tap(find.text('Restart strap'));
      await tester.pump();
      expect(controller.dialog.value, isNull);
      await tester.tap(find.text('Forget this strap'));
      await tester.pump();
      expect(controller.dialog.value, StrapActionsPageState.forgetConfirm);
    });

    testWidgets('every row but the link switch is dead while restarting', (
      tester,
    ) async {
      final controller = await _pump(tester, _fixture());
      controller.restarting.value = true;
      await tester.pump();
      await tester.tap(find.text('Forget this strap'));
      await tester.pump();
      expect(controller.dialog.value, isNull);
    });

    testWidgets('Cancel closes the dialog without a write', (tester) async {
      final fixture = _fixture();
      final controller = await _pump(
        tester,
        fixture,
        before: (controller) => controller.openForgetConfirm(),
      );
      await tester.tap(_button('Cancel'));
      await tester.pump();
      expect(controller.dialog.value, isNull);
      verifyNever(() => fixture.setup.forgetStrap());
    });

    testWidgets('Disconnect disconnects once, even tapped twice', (
      tester,
    ) async {
      final fixture = _fixture();
      final gate = Completer<void>();
      final controller = await _pump(
        tester,
        fixture,
        before: (controller) => controller.openDisconnectConfirm(),
      );
      when(() => fixture.band.disconnect()).thenAnswer((_) => gate.future);
      await tester.tap(_button('Disconnect'));
      await tester.tap(_button('Disconnect'));
      await tester.pump();
      verify(() => fixture.band.disconnect()).called(1);
      gate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      // The leaving dialog keeps its loader.
      expect(
        tester.widget<TdButton>(_button('Disconnect')).icon,
        TdIcons.loader,
      );
      await tester.pumpAndSettle();
      expect(controller.dialog.value, isNull);
    });

    testWidgets('Back closes a dialog, not the page', (tester) async {
      final controller = await _pump(tester, _fixture());
      controller.openForgetConfirm();
      await tester.pumpAndSettle();
      expect(find.text('Forget this strap?'), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(controller.dialog.value, isNull);
      expect(find.text('Forget this strap?'), findsNothing);
      expect(find.byType(StrapActionsView), findsOneWidget);
    });

    testWidgets('a failed disconnect keeps the dialog open', (tester) async {
      final fixture = StrapActionsFixture(
        disconnectFails: true,
        initialLastSyncAt: _twelveMinutesAgo,
      );
      final controller = await _pump(
        tester,
        fixture,
        before: (controller) => controller.openDisconnectConfirm(),
      );
      await tester.tap(_button('Disconnect'));
      await tester.pumpAndSettle();
      expect(controller.disconnectFailed.value, isTrue);
      expect(controller.dialog.value, StrapActionsPageState.disconnectConfirm);
    });

    testWidgets('Restart closes the dialog and restarts once', (tester) async {
      final fixture = _fixture();
      final gate = Completer<StrapRestartOutcome>();
      final controller = await _pump(
        tester,
        fixture,
        before: (controller) => controller.openRestartConfirm(),
      );
      when(() => fixture.restart.restart()).thenAnswer((_) => gate.future);
      await tester.tap(_button('Restart'));
      await tester.pump();
      expect(controller.dialog.value, isNull);
      // The dialog leaves before its button is gone.
      await tester.pump(const Duration(milliseconds: 181));
      await tester.pump();
      expect(find.text('Restarting'), findsOneWidget);
      expect(_button('Restart'), findsNothing);
      verify(() => fixture.restart.restart()).called(1);
      fixture.bandRx.value = unlinked;
      gate.complete(StrapRestartOutcome.accepted);
      await tester.pumpAndSettle();
      expect(controller.restarting.value, isFalse);
      verify(() => fixture.band.open(any())).called(1);
    });

    testWidgets('Forget forgets once, even tapped twice, then closes', (
      tester,
    ) async {
      final fixture = _fixture();
      final gate = Completer<void>();
      final controller = await _pump(
        tester,
        fixture,
        before: (controller) => controller.openForgetConfirm(),
      );
      when(() => fixture.setup.forgetStrap()).thenAnswer((_) => gate.future);
      await tester.tap(_button('Forget'));
      await tester.tap(_button('Forget'));
      await tester.pump();
      verify(() => fixture.setup.forgetStrap()).called(1);
      gate.complete();
      await tester.pumpAndSettle();
      expect(controller.dialog.value, isNull);
    });

    testWidgets('a failed forget keeps the dialog and stays on the page', (
      tester,
    ) async {
      final controller = await _pump(
        tester,
        StrapActionsFixture(
          forgetFails: true,
          initialLastSyncAt: _twelveMinutesAgo,
        ),
        before: (controller) => controller.openForgetConfirm(),
      );
      await tester.tap(_button('Forget'));
      await tester.pumpAndSettle();
      expect(controller.forgetFailed.value, isTrue);
      expect(controller.dialog.value, StrapActionsPageState.forgetConfirm);
    });

    testWidgets('the link switch turns the background link off once', (
      tester,
    ) async {
      final fixture = _fixture();
      final gate = Completer<void>();
      await _pump(tester, fixture);
      when(() => fixture.background.unlink()).thenAnswer((_) => gate.future);
      await tester.tap(find.byType(TdToggle));
      await tester.tap(find.byType(TdToggle));
      await tester.pump();
      verify(() => fixture.background.unlink()).called(1);
      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('the switch is dead when the phone cannot link', (
      tester,
    ) async {
      final fixture = _fixture(link: BackgroundLinkState.unavailable);
      await _pump(tester, fixture);
      await tester.tap(find.byType(TdToggle));
      await tester.pump();
      verifyNever(() => fixture.background.link());
      verifyNever(() => fixture.background.unlink());
    });

    testWidgets('Link strap links once, even tapped twice', (tester) async {
      final fixture = _fixture(link: BackgroundLinkState.notLinked);
      final gate = Completer<void>();
      await _pump(tester, fixture);
      when(() => fixture.background.link()).thenAnswer((_) async {
        await gate.future;
        return BackgroundLinkOutcome.linked;
      });
      await tester.tap(_button('Link strap'));
      await tester.tap(_button('Link strap'));
      await tester.pump();
      verify(() => fixture.background.link()).called(1);
      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('Battery settings opens the phone settings once', (
      tester,
    ) async {
      final fixture = _fixture(link: BackgroundLinkState.notLinked);
      final gate = Completer<void>();
      await _pump(tester, fixture);
      when(
        () => fixture.phone.openBatteryOptimisation(),
      ).thenAnswer((_) => gate.future);
      await tester.tap(find.text('Battery settings'));
      await tester.tap(find.text('Battery settings'));
      await tester.pump();
      verify(() => fixture.phone.openBatteryOptimisation()).called(1);
      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('a failed Battery settings open keeps the page', (
      tester,
    ) async {
      final fixture = _fixture(link: BackgroundLinkState.notLinked)
        ..batterySettingsFail = true;
      await _pump(tester, fixture);
      await tester.tap(find.text('Battery settings'));
      await tester.pumpAndSettle();
      expect(find.text('Link strap'), findsOneWidget);
    });

    testWidgets('Connect connects once, even tapped twice', (tester) async {
      final fixture = _fixture(band: unlinked);
      final gate = Completer<void>();
      await _pump(tester, fixture);
      when(() => fixture.band.open(any())).thenAnswer((_) async {
        await gate.future;
        return fixture.lease;
      });
      await tester.tap(_button('Connect'));
      await tester.tap(_button('Connect'));
      await tester.pump();
      verify(() => fixture.band.open(any())).called(1);
      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('Cancel while reconnecting stops the attempt once', (
      tester,
    ) async {
      final fixture = _fixture(
        band: const BandSessionSnapshot(linkState: BandLinkState.connecting),
      );
      final gate = Completer<void>();
      await _pump(tester, fixture);
      when(() => fixture.band.disconnect()).thenAnswer((_) => gate.future);
      await tester.tap(_button('Cancel'));
      await tester.tap(_button('Cancel'));
      await tester.pump();
      verify(() => fixture.band.disconnect()).called(1);
      gate.complete();
      await tester.pumpAndSettle();
    });
  });

  testWidgets('a failed Connect names the cause', (tester) async {
    final fixture = _fixture(band: const BandSessionSnapshot())
      ..openFails = true;
    final controller = await _pump(tester, fixture);

    await controller.connect();
    await tester.pump();

    expect(find.text("Couldn't connect"), findsOneWidget);
  });

  testWidgets('Connect stays offered after a failed restart', (tester) async {
    await _pump(
      tester,
      _fixture(band: const BandSessionSnapshot()),
      before: (controller) => controller.restartFailed.value = true,
    );

    expect(find.text('Connect'), findsOneWidget);
  });
}
