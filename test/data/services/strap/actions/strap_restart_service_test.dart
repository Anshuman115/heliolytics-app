import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/strap/actions/strap_restart_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockBand extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class _MockLink extends Mock implements BandLink {}

const _connected = BandSessionSnapshot(linkState: BandLinkState.connected);

/// `04 01 0A vv 01 01 2D ...`: the key is reported, group version `vv`.
Uint8List _reported(int version) =>
    Uint8List.fromList([0x04, 0x01, 0x0a, version, 0x01, 0x01, 0x2d, 0x0b, 0]);

/// The same reply with no keys.
Uint8List _absent() => Uint8List.fromList([0x04, 0x01, 0x0a, 0x01, 0x01, 0x00]);

class _Fixture {
  _Fixture(List<Uint8List?> replies, {BandSessionSnapshot? state}) {
    when(() => band.snapshot).thenReturn(Rx(state ?? _connected));
    when(() => band.withLink<StrapRestartOutcome>(any(), any())).thenAnswer((
      call,
    ) {
      final body =
          call.positionalArguments[1]
              as Future<StrapRestartOutcome> Function(BandLink);
      return body(link);
    });
    when(() => band.withLink<int?>(any(), any())).thenAnswer((call) {
      final body =
          call.positionalArguments[1] as Future<int?> Function(BandLink);
      return body(link);
    });
    when(
      () => link.awaitEndpointPayload(any(), timeout: any(named: 'timeout')),
    ).thenAnswer((_) async => replies.removeAt(0));
    when(
      () => link.sendEndpointPayload(
        any(),
        any(),
        encrypt: any(named: 'encrypt'),
      ),
    ).thenAnswer((call) async {
      sent.add(List<int>.of(call.positionalArguments[1] as List<int>));
    });
    service = StrapRestartService(band: band, log: logs.add);
  }

  final _MockBand band = _MockBand();
  final _MockLink link = _MockLink();
  final List<List<int>> sent = [];
  final List<String> logs = [];
  late final StrapRestartService service;
}

const _query = [0x03, 0x00, 0x0a, 0x01, 0x2d];

void main() {
  setUpAll(() {
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(<int>[]);
    registerFallbackValue(Duration.zero);
  });

  test('key absent: only the query goes out, never the write', () async {
    final f = _Fixture([_absent()]);

    final outcome = await f.service.restart();

    expect(outcome, StrapRestartOutcome.unsupported);
    expect(f.sent, [_query]);
    verify(() => f.band.endOwnerHold()).called(1);
  });

  test(
    'key reported: queries the version, writes once, 06 01 accepts',
    () async {
      final f = _Fixture([
        _reported(3),
        Uint8List.fromList([0x06, 0x01]),
      ]);

      final outcome = await f.service.restart();

      expect(outcome, StrapRestartOutcome.accepted);
      expect(f.sent, [
        _query,
        [0x05, 0x0a, 0x03, 0x00, 0x01, 0x2d, 0x0b, 0x01],
      ]);
      expect(f.logs, contains('→ restart write 05 0a 03 00 01 2d 0b 01'));
      expect(f.logs, contains('← restart reply 06 01'));
    },
  );

  test('another strap job is waited for, then the key is read', () async {
    final f = _Fixture([_reported(1)]);
    var busy = true;
    when(() => f.band.withLink<int?>(any(), any())).thenAnswer((call) async {
      if (busy) {
        throw const BandUnavailable(
          'Strap busy',
          heldBy: BandSessionOp.strapConfig,
        );
      }
      return (call.positionalArguments[1] as Future<int?> Function(BandLink))(
        f.link,
      );
    });
    when(
      () => f.band.waitWhileHeldBy(any(), timeout: any(named: 'timeout')),
    ).thenAnswer((_) async => busy = false);

    expect(await f.service.reportsKey(), isTrue);
    expect(f.sent, [_query]);
  });

  test('a link that closes while waiting is not opened again', () async {
    final f = _Fixture([]);
    when(() => f.band.withLink<int?>(any(), any())).thenThrow(
      const BandUnavailable('Strap busy', heldBy: BandSessionOp.sync),
    );
    when(
      () => f.band.waitWhileHeldBy(any(), timeout: any(named: 'timeout')),
    ).thenAnswer((_) async {
      when(
        () => f.band.snapshot,
      ).thenReturn(const BandSessionSnapshot().obs);
    });

    await expectLater(f.service.reportsKey(), throwsA(isA<BandUnavailable>()));
    verify(() => f.band.withLink<int?>(any(), any())).called(1);
  });

  test(
    'a lost ACK is an unknown outcome and the write is not resent',
    () async {
      final f = _Fixture([_reported(1), null]);

      final outcome = await f.service.restart();

      expect(outcome, StrapRestartOutcome.noReply);
      expect(f.sent.where((bytes) => bytes.first == 0x05), hasLength(1));
    },
  );

  test('a link that closes before the ACK is a possible restart', () async {
    final f = _Fixture([_reported(1), Uint8List(0)]);

    final outcome = await f.service.restart();

    expect(outcome, StrapRestartOutcome.disconnected);
    expect(f.sent.where((bytes) => bytes.first == 0x05), hasLength(1));
  });

  test('another reply is a failure', () async {
    final f = _Fixture([
      _reported(1),
      Uint8List.fromList([0x06, 0x00]),
    ]);

    expect(await f.service.restart(), StrapRestartOutcome.failed);
  });

  test('an unanswered query throws and writes nothing', () async {
    final f = _Fixture([null]);

    await expectLater(f.service.restart(), throwsStateError);
    expect(f.sent, [_query]);
  });

  test('a strap that is not connected is never asked or written', () async {
    final f = _Fixture([], state: const BandSessionSnapshot());

    await expectLater(f.service.restart(), throwsStateError);
    await expectLater(f.service.reportsKey(), throwsStateError);
    expect(f.sent, isEmpty);
  });

  test('reportsKey reads the key without writing', () async {
    final present = _Fixture([_reported(1)]);
    expect(await present.service.reportsKey(), isTrue);
    expect(present.sent, [_query]);

    final missing = _Fixture([_absent()]);
    expect(await missing.service.reportsKey(), isFalse);
  });
}
