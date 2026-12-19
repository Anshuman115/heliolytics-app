// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_top_bar.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/models/zepp_sign_in.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/strap/views/strap_header.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_stuck_sync.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/app/routes/middlewares/setup_gate_middleware.dart';

import '../../support/getx_test_helpers.dart';
import '../../support/memory_settings.dart';
import '../../support/memory_store.dart';
import '../../support/strap_state_cleaner_support.dart';
import '../modules/strap/strap_test_support.dart';
import '../modules/today/today_test_support.dart';

const String _key = '4A9F22B1C0D38E7F5A162C9B44DE10F2';
const String _mac = 'AA:BB:CC:DD:EE:FF';

/// The lifecycle a GetxService mock must answer when Get puts it.
mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockBandService extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class _MockSyncService extends Mock
    with _ServiceLifecycle
    implements SyncOrchestratorService {}

class _MockZeppService extends Mock
    with _ServiceLifecycle
    implements ZeppSignInService {}

/// A secure store whose address read fails, as a locked keystore does.
class _UnreadableMacStore extends MemoryStore {
  @override
  Future<String?> read(String key) async {
    if (key == strapMacStorageKey) {
      throw StateError('keystore unavailable');
    }
    return super.read(key);
  }
}

/// The shell's Today tab as far as this route test needs it: the real Today
/// header chip or stuck-sync chip over a real [TodayController], showing the
/// day kept across the trip.
class _ChipHome extends StatelessWidget {
  const _ChipHome({required this.controller, required this.stuck});

  final TodayController controller;

  /// Draws the stuck-sync bar instead of the standard Today header.
  final bool stuck;

  @override
  Widget build(BuildContext context) {
    void openStrap() => Get.toNamed<void>(Routes.strap);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (stuck)
              TodayStuckTopBar(
                controller: controller,
                state: TodayPageState.syncFailed,
                onOpenStrap: openStrap,
              )
            else
              TdTopBar(
                kind: TopBarKind.todayBell,
                title: controller.title,
                status: controller.offline
                    ? TodayCopy.offline
                    : TodayCopy.percent(controller.batteryPercent.value),
                onStatus: openStrap,
              ),
            Expanded(
              child: Center(
                child: Text('day ${controller.selectedDayKey.value}'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  setUpAll(() {
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(Duration.zero);
    registerFallbackValue(const UserProfile());
    registerFallbackValue(const DayBundle());
    registerFallbackValue('');
  });

  tearDown(resetGetx);

  late MemoryStore store;
  late AuthKeyStorage auth;
  late SetupStateService setup;
  late _MockBandService bandService;
  late _MockSyncService syncService;
  late StrapFixture strap;

  /// Starts the app the way [main] does: read the saved pairing and the cold
  /// start step before the first screen, then register the services the strap
  /// and setup routes bind to.
  Future<void> boot({
    bool onboardingDone = true,
    bool hasKey = true,
    bool hasMac = true,
    bool pending = false,
    MemoryStore? seeded,
  }) async {
    store = seeded ?? MemoryStore();
    if (hasKey) store.data[authKeyStorageKey] = _key;
    if (hasMac) store.data[strapMacStorageKey] = _mac;
    if (pending) await testSettings.set(strapSetupPendingStorageKey, true);
    auth = AuthKeyStorage(store: store, settings: testSettings);

    // The setup screens read these services through their real bindings.
    bandService = _MockBandService();
    syncService = _MockSyncService();
    final zeppService = _MockZeppService();
    when(
      () => bandService.bluetoothState(),
    ).thenAnswer((_) async => BandRadioState.ready);
    when(
      () => bandService.bluetoothChanges,
    ).thenAnswer((_) => const Stream<BandRadioState>.empty());
    when(() => bandService.turnBluetoothOn()).thenAnswer((_) async {});
    when(() => bandService.forget()).thenAnswer((_) async {});
    when(() => bandService.disconnect()).thenAnswer((_) async {});
    when(() => syncService.scheduleAutoConnect()).thenAnswer((_) async {});
    when(
      () => zeppService.availability(),
    ).thenAnswer((_) async => const ZeppSignInCapability(available: false));

    // Strap keeps its own fixture over the saved strap, as the app does.
    strap = StrapFixture(
      initialHasKey: hasKey,
      initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
      healthState: healthReady(reported: 85, choice: 85),
    );

    setup = SetupStateService(
      profiles: UserProfileStorage(testSettings),
      auth: auth,
      band: bandService,
      strapState: cleanerFor(auth, testSettings),
      onboardingDone: onboardingDone,
      hasKey: hasKey,
      coldStartResume: await strapSetupResume(auth),
    );
    Get.put<SetupStateService>(setup, permanent: true);
    Get.put<BandSessionService>(bandService, permanent: true);
    Get.put<SyncOrchestratorService>(syncService, permanent: true);
    Get.put<ZeppSignInService>(zeppService, permanent: true);
    strap.put();
  }

  Widget app(Widget Function() home) => GetMaterialApp(
    theme: tdTheme(TdMode.light, TdDayState.on),
    initialRoute: Routes.home,
    getPages: [
      for (final page in AppPages.pages)
        if (page.name == Routes.home)
          GetPage<void>(
            name: page.name,
            page: home,
            middlewares: page.middlewares,
          )
        else if (page.name == Routes.strap)
          // The fixture already holds the Strap controller this route binds.
          GetPage<void>(
            name: page.name,
            page: page.page,
            middlewares: page.middlewares,
          )
        else
          page,
    ],
  );

  Future<TodayController> pumpToday(
    WidgetTester tester, {
    TodayFixture? fixture,
    bool stuck = false,
  }) async {
    final today =
        fixture ??
        (TodayFixture()
          ..bandState = Rx(
            const BandSessionSnapshot(linkState: BandLinkState.connected),
          )
          ..lastSyncedAt = istAt(9, 40));
    when(() => today.auth.hasKey()).thenAnswer((_) async => true);
    when(() => today.auth.hasMac()).thenAnswer((_) async => true);
    final controller = today.put();
    await controller.load();
    await tester.pumpWidget(
      app(() => _ChipHome(controller: controller, stuck: stuck)),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  Future<void> tapChip(WidgetTester tester) async {
    final bar = find.byWidgetPredicate(
      (widget) => widget is TdTopBar || widget is TodayStuckTopBar,
    );
    final chip = find
        .descendant(of: bar, matching: find.byType(GestureDetector))
        .last;
    await tester.tap(chip);
    await tester.pumpAndSettle();
  }

  Future<void> goBack(WidgetTester tester) async {
    await tester.tap(find.byIcon(TdIcons.chevronLeft).first);
    await tester.pumpAndSettle();
  }

  Future<void> expectOneHome(WidgetTester tester) async {
    expect(Get.currentRoute, Routes.home);
    expect(find.byType(_ChipHome), findsOneWidget);
    expect(Get.key.currentState!.canPop(), isFalse);
  }

  group('a paired, set-up phone opens Strap from every chip', () {
    final cases =
        <String, (TodayFixture Function(), TodayStrapChipState, bool)>{
          'normal': (
            () => TodayFixture()
              ..bandState = Rx(
                const BandSessionSnapshot(linkState: BandLinkState.connected),
              )
              ..lastSyncedAt = istAt(9, 40),
            TodayStrapChipState.connected,
            false,
          ),
          'Bluetooth off': (
            () => TodayFixture()
              ..bluetooth = BandRadioState.off
              ..lastSyncedAt = istAt(9, 40),
            TodayStrapChipState.bluetoothOff,
            false,
          ),
          'sync failed': (
            () => TodayFixture()
              ..bandState = Rx(
                const BandSessionSnapshot(linkState: BandLinkState.connected),
              )
              ..syncRun = Rx(
                const SyncRunSnapshot(outcome: SyncFailed('stopped')),
              )
              ..lastSyncedAt = istAt(9, 40),
            TodayStrapChipState.syncFailing,
            true,
          ),
          'battery unavailable': (
            () => TodayFixture()
              ..battery = null
              ..bandState = Rx(
                const BandSessionSnapshot(linkState: BandLinkState.connected),
              )
              ..lastSyncedAt = istAt(9, 40),
            TodayStrapChipState.batteryUnknown,
            false,
          ),
          'reconnecting': (
            () => TodayFixture()
              ..bandState = Rx(
                const BandSessionSnapshot(linkState: BandLinkState.connecting),
              )
              ..lastSyncedAt = istAt(9, 40),
            TodayStrapChipState.connecting,
            false,
          ),
        };

    for (final MapEntry(key: state, value: entry) in cases.entries) {
      testWidgets('$state: chip opens Strap; Back keeps the day', (
        tester,
      ) async {
        await boot();
        final (fixture, expected, stuck) = entry;
        final controller = await pumpToday(
          tester,
          fixture: fixture(),
          stuck: stuck,
        );
        expect(controller.strapChipState, expected);

        await tapChip(tester);

        expect(Get.currentRoute, Routes.strap);
        expect(find.byType(StrapView), findsOneWidget);

        await goBack(tester);

        await expectOneHome(tester);
        expect(controller.selectedDayKey.value, todayKey);
        expect(find.text('day $todayKey'), findsOneWidget);
      });
    }
  });

  group('cold and warm starts after a recoverable failure', () {
    testWidgets(
      'a failed first sync stays Home and the chip still opens Strap',
      (tester) async {
        await boot(pending: true);
        final controller = await pumpToday(
          tester,
          fixture: TodayFixture()
            ..bandState = Rx(
              const BandSessionSnapshot(
                linkState: BandLinkState.error,
                failure: BandFailure.linkLost,
              ),
            )
            ..syncRun = Rx(
              const SyncRunSnapshot(outcome: SyncFailed('stopped')),
            )
            ..lastSyncedAt = istAt(9, 40),
        );

        expect(Get.currentRoute, Routes.home);
        expect(find.byType(StrapView), findsNothing);
        expect(controller.syncFailed, isNotNull);

        await tapChip(tester);
        expect(Get.currentRoute, Routes.strap);
        await goBack(tester);
        await expectOneHome(tester);
        expect(controller.selectedDayKey.value, todayKey);
      },
    );

    testWidgets('a warm restart over the same pairing stays Home', (
      tester,
    ) async {
      final seeded = MemoryStore();
      await boot(pending: true, seeded: seeded);
      await pumpToday(tester);
      expect(Get.currentRoute, Routes.home);

      // Kill the UI and start the services again over the same storage.
      await tester.pumpWidget(const SizedBox.shrink());
      resetGetx();
      await boot(pending: true, seeded: seeded);
      final controller = await pumpToday(tester);

      expect(Get.currentRoute, Routes.home);
      expect(find.byType(StrapView), findsNothing);
      await tapChip(tester);
      expect(Get.currentRoute, Routes.strap);
      await goBack(tester);
      await expectOneHome(tester);
      expect(controller.selectedDayKey.value, todayKey);
    });

    testWidgets('an unreadable strap address stays Home; pairing is kept', (
      tester,
    ) async {
      final locked = _UnreadableMacStore()
        ..data.addAll({authKeyStorageKey: _key, strapMacStorageKey: _mac});
      await boot(seeded: locked);
      final controller = await pumpToday(tester);

      expect(Get.currentRoute, Routes.home);
      expect(find.byType(StrapView), findsNothing);
      expect(locked.data[strapMacStorageKey], _mac);

      await tapChip(tester);
      expect(Get.currentRoute, Routes.strap);
      await goBack(tester);
      await expectOneHome(tester);
      expect(controller.selectedDayKey.value, todayKey);
    });
  });

  group('setup entries', () {
    testWidgets('a fresh install opens Welcome', (tester) async {
      await boot(onboardingDone: false, hasKey: false);
      await tester.pumpWidget(app(() => const SizedBox()));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.intro);
      expect(find.text('Your baseline'), findsOneWidget);
    });

    testWidgets('a key without a strap resumes at the Bluetooth step', (
      tester,
    ) async {
      await boot(hasMac: false);
      await tester.pumpWidget(app(() => const SizedBox()));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.setupBluetooth);
    });

    testWidgets('a missing key opens the Auth key step', (tester) async {
      await boot(hasKey: false, hasMac: false);
      await tester.pumpWidget(app(() => const SizedBox()));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.auth);
    });

    testWidgets('an explicit Forget opens the Auth key step', (tester) async {
      await boot();
      await pumpToday(tester);

      await setup.forgetStrap();
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.auth);
    });

    testWidgets(
      'a deliberate re-pair opens Bluetooth and cancelling returns to Strap',
      (tester) async {
        await boot();
        final controller = await pumpToday(tester);

        await tapChip(tester);
        expect(Get.currentRoute, Routes.strap);

        await tester.tap(
          find.descendant(
            of: find.byType(StrapHeader),
            matching: find.byIcon(TdIcons.bluetooth),
          ),
        );
        await tester.pumpAndSettle();
        expect(Get.currentRoute, Routes.setupBluetooth);

        // Cancelling the re-pair returns to Strap, not to key entry.
        await goBack(tester);
        expect(Get.currentRoute, Routes.strap);
        expect(find.byType(StrapView), findsOneWidget);

        await goBack(tester);
        await expectOneHome(tester);
        expect(controller.selectedDayKey.value, todayKey);
      },
    );
  });
}
