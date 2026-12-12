import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:share_plus/share_plus.dart';

import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/data_dump/controllers/data_dump_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../support/data_dump_test_support.dart';

void main() {
  late MockStrapDumpService service;
  late List<ShareParams> shared;
  late Future<ShareResult> Function(ShareParams) share;

  setUp(() {
    service = MockStrapDumpService();
    when(() => service.stop()).thenReturn(null);
    shared = [];
    share = (params) async {
      shared.add(params);
      return const ShareResult('', ShareResultStatus.success);
    };
  });

  DataDumpController controller({
    DataDumpOrigin origin = DataDumpOrigin.setup,
  }) =>
      DataDumpController(dump: service, origin: origin, share: (p) => share(p));

  /// Makes the next run wait on [gate] and hands back its progress callback.
  ({Completer<DumpResult> gate, List<void Function(DumpProgress)> callbacks})
  hold() {
    final gate = Completer<DumpResult>();
    final callbacks = <void Function(DumpProgress)>[];
    when(() => service.run(onProgress: any(named: 'onProgress'))).thenAnswer((
      invocation,
    ) {
      callbacks.add(
        invocation.namedArguments[#onProgress] as void Function(DumpProgress),
      );
      return gate.future;
    });
    return (gate: gate, callbacks: callbacks);
  }

  test('starts ready and says where it was opened from', () {
    expect(controller().state.value, DataDumpState.ready);
    expect(controller().fromSetup, isTrue);
    expect(controller(origin: DataDumpOrigin.settings).fromSetup, isFalse);
  });

  test(
    'saving follows the reader progress, then ends saved with the zip',
    () async {
      final run = hold();
      final c = controller();

      final started = c.start();
      expect(c.state.value, DataDumpState.saving);

      run.callbacks.single(
        const DumpProgress(
          typesDone: 23,
          typesTotal: 48,
          bytes: 41000000,
          code: '0x07',
          page: 12,
        ),
      );
      expect(c.progress.value.typesDone, 23);
      expect(c.progress.value.code, '0x07');
      expect(c.progress.value.page, 12);

      final result = dumpResult(cut: ['0x07', '0x2C']);
      run.gate.complete(result);
      await started;

      expect(c.state.value, DataDumpState.saved);
      expect(c.result.value, same(result));
      expect(c.stoppedBy.value, isNull);
    },
  );

  test('a second start while saving runs nothing more', () async {
    final run = hold();
    final c = controller();

    final first = c.start();
    await c.start();
    await c.start();

    verify(() => service.run(onProgress: any(named: 'onProgress'))).called(1);
    run.gate.complete(dumpResult());
    await first;
  });

  test('progress from an earlier run never reaches a later one', () async {
    final first = hold();
    final c = controller();
    final firstDone = c.start();
    first.gate.complete(
      dumpResult(
        stop: const DumpStop(DumpStopReason.disconnected, atType: '0x2C'),
      ),
    );
    await firstDone;
    expect(c.state.value, DataDumpState.stopped);

    final second = hold();
    final secondDone = c.start();
    second.callbacks.single(const DumpProgress(typesDone: 2, typesTotal: 9));
    first.callbacks.single(const DumpProgress(typesDone: 40, typesTotal: 48));

    expect(c.progress.value.typesDone, 2);
    expect(c.progress.value.typesTotal, 9);
    second.gate.complete(dumpResult());
    await secondDone;
  });

  test('a disconnect stops the page at the type it reached', () async {
    final run = hold();
    final c = controller();
    final done = c.start();
    run.gate.complete(
      dumpResult(
        stop: const DumpStop(DumpStopReason.disconnected, atType: '0x2C'),
      ),
    );
    await done;

    expect(c.state.value, DataDumpState.stopped);
    expect(c.stoppedBy.value, DataDumpStop.disconnected);
    expect(c.stopAtType.value, '0x2C');
    expect(c.result.value, isNotNull);
  });

  test('fast charge stops the page', () async {
    final run = hold();
    final c = controller();
    final done = c.start();
    run.gate.complete(
      dumpResult(
        stop: const DumpStop(DumpStopReason.fastCharge, atType: '0x49'),
      ),
    );
    await done;

    expect(c.state.value, DataDumpState.stopped);
    expect(c.stoppedBy.value, DataDumpStop.fastCharge);
  });

  test('a busy strap stops the page with no zip', () async {
    when(() => service.run(onProgress: any(named: 'onProgress'))).thenAnswer(
      (_) => Future.error(const BandUnavailable('Wait for the current sync')),
    );
    final c = controller();
    await c.start();

    expect(c.state.value, DataDumpState.stopped);
    expect(c.stoppedBy.value, DataDumpStop.leaseBusy);
    expect(c.stopMessage.value, 'Wait for the current sync');
    expect(c.result.value, isNull);
  });

  test(
    'a strap that cannot be reached is a failed stop, not a busy one',
    () async {
      when(() => service.run(onProgress: any(named: 'onProgress'))).thenAnswer(
        (_) => Future.error(
          const BandUnavailable(
            'Bluetooth is off.',
            failure: BandFailure.bluetoothOff,
          ),
        ),
      );
      final c = controller();
      await c.start();

      expect(c.stoppedBy.value, DataDumpStop.failed);
      expect(c.stopMessage.value, 'Bluetooth is off.');
    },
  );

  test(
    'an unexpected error is a failed stop and Try again can start again',
    () async {
      when(
        () => service.run(onProgress: any(named: 'onProgress')),
      ).thenAnswer((_) => Future.error(StateError('disk full')));
      final c = controller();
      await c.start();
      expect(c.state.value, DataDumpState.stopped);
      expect(c.stoppedBy.value, DataDumpStop.failed);
      expect(c.stopMessage.value, isNull);

      final run = hold();
      final again = c.start();
      expect(c.state.value, DataDumpState.saving);
      expect(c.stoppedBy.value, isNull);
      run.gate.complete(dumpResult());
      await again;
      expect(c.state.value, DataDumpState.saved);
    },
  );

  test(
    'Stop asks the run to end once and ends stopped with the partial zip',
    () async {
      final run = hold();
      final c = controller();
      final done = c.start();

      c
        ..stop()
        ..stop();
      expect(c.stopping.value, isTrue);
      verify(() => service.stop()).called(1);
      expect(c.state.value, DataDumpState.saving);

      run.gate.complete(
        dumpResult(
          stop: const DumpStop(DumpStopReason.userStopped, atType: '0x13'),
        ),
      );
      await done;
      expect(c.state.value, DataDumpState.stopped);
      expect(c.stoppedBy.value, DataDumpStop.userStopped);
      expect(c.stopAtType.value, '0x13');
    },
  );

  test('Stop does nothing when no dump runs', () {
    final c = controller()..stop();

    expect(c.stopping.value, isFalse);
    verifyNever(() => service.stop());
  });

  test('leaving the page ends the run and drops its result', () async {
    final run = hold();
    final c = controller();
    final done = c.start();

    c.onClose();
    verify(() => service.stop()).called(1);

    run.gate.complete(dumpResult());
    await done;
    expect(c.state.value, DataDumpState.saving);
    expect(c.result.value, isNull);
  });

  group('export', () {
    Future<DataDumpController> saved() async {
      when(
        () => service.run(onProgress: any(named: 'onProgress')),
      ).thenAnswer((_) async => dumpResult());
      final c = controller();
      await c.start();
      return c;
    }

    test('opens the share sheet with the zip', () async {
      final c = await saved();

      expect(await c.export(), isTrue);

      expect(shared.single.files!.single.path, '/private/dumps/helio_dump.zip');
      expect(c.exportFailed.value, isFalse);
      expect(c.exporting.value, isFalse);
    });

    test('a closed share sheet is not a failure and not a success', () async {
      share = (_) async => const ShareResult('', ShareResultStatus.dismissed);
      final c = await saved();

      expect(await c.export(), isFalse);
      expect(c.exportFailed.value, isFalse);
    });

    test('a share failure shows its line and never reports success', () async {
      share = (_) async => throw StateError('no share target');
      final c = await saved();

      expect(await c.export(), isFalse);
      expect(c.exportFailed.value, isTrue);
      expect(c.exporting.value, isFalse);
    });

    test('a later export clears the failure', () async {
      share = (_) async => throw StateError('no share target');
      final c = await saved();
      await c.export();
      share = (params) async =>
          const ShareResult('', ShareResultStatus.success);

      expect(await c.export(), isTrue);
      expect(c.exportFailed.value, isFalse);
    });

    test('there is nothing to export before a zip exists', () async {
      final c = controller();

      expect(await c.export(), isFalse);
      expect(shared, isEmpty);
    });

    test('a second export while the sheet opens is ignored', () async {
      final gate = Completer<ShareResult>();
      share = (params) {
        shared.add(params);
        return gate.future;
      };
      final c = await saved();

      final first = c.export();
      expect(await c.export(), isFalse);
      gate.complete(const ShareResult('', ShareResultStatus.success));
      expect(await first, isTrue);
      expect(shared, hasLength(1));
    });
  });

  test(
    'the controller only runs, stops and reads results of the dump service',
    () async {
      final run = hold();
      final c = controller();
      final done = c.start();
      run.gate.complete(dumpResult());
      await done;

      verify(() => service.run(onProgress: any(named: 'onProgress'))).called(1);
      verifyNoMoreInteractions(service);
    },
  );
}
