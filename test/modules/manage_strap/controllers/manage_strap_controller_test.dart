import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/strap_firmware.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_scanner.dart';
import 'package:heliolytics/modules/manage_strap/controllers/manage_strap_controller.dart';

import '../manage_strap_test_support.dart';

void main() {
  setUpAll(registerManageStrapFallbacks);

  group('state', () {
    test('details before a firmware check', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;

      expect(controller.state, ManageStrapState.details);
    });

    test('rename while the sheet is open', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;

      controller.openRename();

      expect(controller.state, ManageStrapState.rename);
      expect(controller.renameDraft.value, 'Helio strap');
    });

    test('rename saving while the save is open', () async {
      final harness = ManageStrapHarness()..saveGate = Completer<void>();
      final controller = harness.controller();
      await controller.loaded;
      controller.openRename();

      final saving = controller.saveRename();

      expect(controller.state, ManageStrapState.renameSaving);
      harness.saveGate!.complete();
      await saving;
    });

    test('rename failed when the save throws', () async {
      final harness = ManageStrapHarness();
      when(
        () => harness.auth.saveName(any()),
      ).thenAnswer((_) async => throw Exception('boom'));
      final controller = harness.controller();
      await controller.loaded;
      controller.openRename();

      await controller.saveRename();

      expect(controller.state, ManageStrapState.renameFailed);
    });

    test('forget confirm while the sheet is open', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;

      controller.openForget();

      expect(controller.state, ManageStrapState.forgetConfirm);
    });

    test('pair another while the sheet is open', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;

      await controller.startPair();

      expect(controller.state, ManageStrapState.pairAnother);
      await controller.stopPair();
    });

    test('firmware checking while the check is open', () async {
      final harness = ManageStrapHarness()..checkGate = Completer<void>();
      final controller = harness.controller();
      await controller.loaded;

      final checking = controller.checkFirmware();

      expect(controller.state, ManageStrapState.firmwareChecking);
      harness.checkGate!.complete();
      await checking;
    });

    test('update available when a check offers a newer version', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;

      await controller.checkFirmware();

      expect(controller.state, ManageStrapState.updateAvailable);
    });

    test('installing while the install is open', () async {
      final harness = ManageStrapHarness()..installGate = Completer<void>();
      final controller = harness.controller();
      await controller.loaded;
      await controller.checkFirmware();

      final installing = controller.installUpdate();

      expect(controller.state, ManageStrapState.installing);
      expect(controller.installPct, 58);
      harness.installGate!.complete();
      await installing;
    });

    test('failed when the install throws', () async {
      final harness = ManageStrapHarness();
      when(
        () => harness.firmwareSvc.install(),
      ).thenAnswer((_) async => throw Exception('dropped'));
      final controller = harness.controller();
      await controller.loaded;
      await controller.checkFirmware();

      await controller.installUpdate();

      expect(controller.state, ManageStrapState.failed);
    });

    test('done after the install finishes', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;
      await controller.checkFirmware();

      await controller.installUpdate();

      expect(controller.state, ManageStrapState.done);
    });

    test('up to date when the check finds nothing new', () async {
      final harness = ManageStrapHarness(
        firmware: const StrapFirmware(installedVersion: 'v2.1.8'),
      );
      final controller = harness.controller();
      await controller.loaded;

      await controller.checkFirmware();

      expect(controller.state, ManageStrapState.upToDate);
    });

    test('charge first below 30 percent', () async {
      final harness = ManageStrapHarness(level: 29);
      final controller = harness.controller();
      await controller.loaded;

      await controller.checkFirmware();

      expect(controller.state, ManageStrapState.chargeFirst);
    });

    test('update available at exactly 30 percent', () async {
      final harness = ManageStrapHarness(level: 30);
      final controller = harness.controller();
      await controller.loaded;

      await controller.checkFirmware();

      expect(controller.state, ManageStrapState.updateAvailable);
    });

    test('charge first falls back to the saved level', () async {
      final harness = ManageStrapHarness(level: null, savedLevel: 15);
      final controller = harness.controller();
      await controller.loaded;

      await controller.checkFirmware();

      expect(controller.state, ManageStrapState.chargeFirst);
    });

    test('offline when the phone is offline', () async {
      final harness = ManageStrapHarness();
      harness.connectivity.offline.value = true;
      final controller = harness.controller();
      await controller.loaded;

      expect(controller.state, ManageStrapState.offline);
    });

    test('strap away when the link is not connected', () async {
      final harness = ManageStrapHarness(connected: false);
      final controller = harness.controller();
      await controller.loaded;

      expect(controller.state, ManageStrapState.strapAway);
    });

    test('renamed after a rename saves', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;
      controller.openRename();
      controller.updateRenameDraft('Wrist strap');

      await controller.saveRename();

      expect(controller.state, ManageStrapState.renamed);
      expect(controller.strapName.value, 'Wrist strap');
    });

    test('the rename sheet closes when cancelled', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;
      controller.openRename();

      controller.cancelRename();

      expect(controller.state, ManageStrapState.details);
      expect(controller.renameOpen.value, isFalse);
    });
  });

  group('rules', () {
    test('the rename draft stops at 24 characters', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;
      controller.openRename();

      controller.updateRenameDraft('a' * 30);

      expect(controller.renameDraft.value.length, 24);
    });

    test('an empty name is not saved', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;
      controller.openRename();
      controller.updateRenameDraft('   ');

      await controller.saveRename();

      expect(harness.savedNames, isEmpty);
    });

    test('a second rename tap returns the open save', () async {
      final harness = ManageStrapHarness()..saveGate = Completer<void>();
      final controller = harness.controller();
      await controller.loaded;
      controller.openRename();

      final first = controller.saveRename();
      final second = controller.saveRename();

      expect(identical(first, second), isTrue);
      harness.saveGate!.complete();
      await first;
      expect(harness.savedNames, ['Helio strap']);
    });

    test(
      'a failed rename keeps the old name and Retry sends the draft',
      () async {
        final harness = ManageStrapHarness();
        var calls = 0;
        when(() => harness.auth.saveName(any())).thenAnswer((call) async {
          calls++;
          harness.savedNames.add(call.positionalArguments.first as String);
          if (calls == 1) throw Exception('offline');
        });
        final controller = harness.controller();
        await controller.loaded;
        controller.openRename();
        controller.updateRenameDraft('Wrist strap');

        await controller.saveRename();
        expect(controller.strapName.value, 'Helio strap');
        expect(controller.renameSaveFailed.value, isTrue);

        await controller.retryRename();
        expect(harness.savedNames, ['Wrist strap', 'Wrist strap']);
        expect(controller.strapName.value, 'Wrist strap');
        expect(controller.renameSaveFailed.value, isFalse);
      },
    );

    test('a second firmware check returns the open one', () async {
      final harness = ManageStrapHarness()..checkGate = Completer<void>();
      final controller = harness.controller();
      await controller.loaded;

      final first = controller.checkFirmware();
      final second = controller.checkFirmware();

      expect(identical(first, second), isTrue);
      harness.checkGate!.complete();
      await first;
      expect(harness.checkCalls, [manageNow]);
    });

    test('a failed check keeps the last firmware value', () async {
      final harness = ManageStrapHarness();
      when(
        () => harness.firmwareSvc.check(at: any(named: 'at')),
      ).thenAnswer((_) async => throw Exception('offline'));
      final controller = harness.controller();
      await controller.loaded;

      await controller.checkFirmware();

      expect(controller.firmwareCheckFailed.value, isTrue);
      expect(controller.firmware.value?.installedVersion, 'v2.1.8');
      expect(controller.state, ManageStrapState.details);
    });

    test('a second install tap returns the open one', () async {
      final harness = ManageStrapHarness()..installGate = Completer<void>();
      final controller = harness.controller();
      await controller.loaded;
      await controller.checkFirmware();

      final first = controller.installUpdate();
      final second = controller.installUpdate();

      expect(identical(first, second), isTrue);
      harness.installGate!.complete();
      await first;
      expect(harness.installCalls, 1);
    });

    test('Retry installs again after a failure', () async {
      final harness = ManageStrapHarness();
      var calls = 0;
      when(() => harness.firmwareSvc.install()).thenAnswer((_) async {
        calls++;
        if (calls == 1) throw Exception('dropped');
        return const StrapFirmware(installedVersion: 'v2.2.0', installPct: 100);
      });
      final controller = harness.controller();
      await controller.loaded;
      await controller.checkFirmware();

      await controller.installUpdate();
      expect(controller.state, ManageStrapState.failed);

      await controller.retryInstall();
      expect(controller.state, ManageStrapState.done);
    });

    test('Later returns to the details page', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;
      await controller.checkFirmware();

      controller.dismissUpdate();

      expect(controller.state, ManageStrapState.details);
    });

    test('the hero shows the name and id from the saved strap', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;

      expect(controller.heroName, 'Helio strap');
      expect(controller.heroId, '..A3F2');
      expect(controller.strapLabel, 'HELIO STRAP ..A3F2');
    });
  });

  group('pair another', () {
    test('lists straps strongest first with near and far', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;
      await controller.startPair();

      harness.scanHits.add(const [
        BandScanHit(id: 'far', name: 'Helio strap ..09DE', rssi: -81),
        BandScanHit(id: 'near', name: 'Helio strap ..B71C', rssi: -52),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(controller.candidates.map((c) => c.id), ['near', 'far']);
      expect(controller.candidates.first.near, isTrue);
      expect(controller.candidates.last.near, isFalse);
      await controller.stopPair();
    });

    test('a rescan keeps each strap\'s proximity readings', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;
      await controller.startPair();
      // Three readings at -90 and two at -60 put the median at -90 (far);
      // a rescan that forgot them would read the next -60 alone as near.
      for (final rssi in [-90, -90, -90, -60]) {
        harness.scanHits.add([
          BandScanHit(id: 'AA', name: 'Helio strap ..B71C', rssi: rssi),
        ]);
      }
      await Future<void>.delayed(Duration.zero);
      await controller.stopPair();

      await controller.startPair();
      harness.scanHits.add(const [
        BandScanHit(id: 'AA', name: 'Helio strap ..B71C', rssi: -60),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(controller.candidates.single.near, isFalse);
      await controller.stopPair();
    });

    test('pairing saves the candidate and closes the sheet', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;
      await controller.startPair();
      harness.scanHits.add(const [
        BandScanHit(id: 'AA:BB', name: 'Helio strap ..B71C', rssi: -52),
      ]);
      await Future<void>.delayed(Duration.zero);

      await controller.pairWith(controller.candidates.first);

      expect(harness.pairCalls.single.mac, 'AA:BB');
      expect(harness.pairCalls.single.name, 'Helio strap ..B71C');
      expect(controller.pairOpen.value, isFalse);
      expect(controller.strapMac.value, 'AA:BB');
      expect(harness.scanStops, 1);
    });

    test('a second pair tap returns the open one', () async {
      final harness = ManageStrapHarness()..pairGate = Completer<void>();
      final controller = harness.controller();
      await controller.loaded;
      await controller.startPair();
      const candidate = PairCandidate(
        id: 'AA:BB',
        name: 'Helio',
        rssi: -52,
        near: true,
      );

      final first = controller.pairWith(candidate);
      final second = controller.pairWith(candidate);

      expect(identical(first, second), isTrue);
      harness.pairGate!.complete();
      await first;
      expect(harness.pairCalls, hasLength(1));
    });

    test('a failed pairing keeps the sheet open', () async {
      final harness = ManageStrapHarness();
      when(
        () => harness.band.pairWith(any(), name: any(named: 'name')),
      ).thenAnswer((_) async => throw Exception('bluetooth off'));
      final controller = harness.controller();
      await controller.loaded;
      await controller.startPair();
      const candidate = PairCandidate(
        id: 'AA:BB',
        name: 'Helio',
        rssi: -52,
        near: true,
      );

      await controller.pairWith(candidate);

      expect(controller.pairFailed.value, isTrue);
      expect(controller.pairOpen.value, isTrue);
      await controller.stopPair();
    });
  });

  group('forget', () {
    test('success forgets, then closes the sheet', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;
      controller.openForget();

      await controller.confirmForget();

      expect(harness.events, ['forget']);
      expect(controller.forgetOpen.value, isFalse);
      verify(() => harness.setup.forgetStrap()).called(1);
    });

    test('a failure keeps the sheet open and stays', () async {
      final harness = ManageStrapHarness(forgetFails: true);
      final controller = harness.controller();
      await controller.loaded;
      controller.openForget();

      await controller.confirmForget();

      expect(controller.forgetOpen.value, isTrue);
      expect(controller.state, ManageStrapState.forgetConfirm);
      expect(harness.events, isEmpty);
    });

    test('a second confirm while one runs does nothing', () async {
      final harness = ManageStrapHarness()..forgetGate = Completer<void>();
      final controller = harness.controller();
      await controller.loaded;
      controller.openForget();

      final first = controller.confirmForget();
      final second = controller.confirmForget();
      harness.forgetGate!.complete();
      await Future.wait([first, second]);

      expect(harness.forgetCalls, 1);
      expect(harness.events, ['forget']);
    });

    test('after a failure the same button tries again', () async {
      final harness = ManageStrapHarness(forgetFails: true);
      final controller = harness.controller();
      await controller.loaded;
      controller.openForget();
      await controller.confirmForget();

      await controller.confirmForget();

      expect(harness.forgetCalls, 2);
    });
  });

  group('scan and toast', () {
    test('scanStrap connects once and a second call joins it', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;

      final first = controller.scanStrap();
      final second = controller.scanStrap();
      await Future.wait([first, second]);

      expect(harness.connects, 1);
    });

    test('a failed connect names the cause and the state stays', () async {
      final harness = ManageStrapHarness(connected: false);
      when(
        () => harness.band.open(any()),
      ).thenThrow(const BandUnavailable('Turn Bluetooth on'));
      final controller = harness.controller();
      await controller.loaded;

      await controller.scanStrap();

      expect(controller.state, ManageStrapState.strapAway);
      expect(controller.connectError.value, 'Turn Bluetooth on');
    });

    test('dismissRenamed clears the Renamed state', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;
      controller.openRename();
      await controller.saveRename();
      expect(controller.state, ManageStrapState.renamed);

      controller.dismissRenamed();

      expect(controller.state, ManageStrapState.details);
    });
  });

  group('request order', () {
    test('an older load never replaces a newer one', () async {
      final harness = ManageStrapHarness(name: 'Old');
      final gate = Completer<void>();
      var calls = 0;
      when(() => harness.auth.readName()).thenAnswer((_) async {
        calls++;
        if (calls == 1) {
          await gate.future;
          return 'Old';
        }
        return 'New';
      });
      final controller = harness.controller();
      await Future<void>.delayed(Duration.zero);

      final second = controller.load();
      gate.complete();
      await second;

      expect(controller.strapName.value, 'New');
    });

    test('load reads the saved strap before the firmware', () async {
      final harness = ManageStrapHarness();
      final controller = harness.controller();
      await controller.loaded;

      expect(controller.lastSyncAt.value, manageSyncedAt);
      expect(controller.firmware.value?.installedVersion, 'v2.1.8');
      expect(controller.status.value.name, 'ready');
    });
  });
}
