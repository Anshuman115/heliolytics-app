import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/capabilities/strap_advertised_types.dart';
import 'package:heliolytics/app/data/services/strap/endpoint_list/strap_endpoint_list.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/link/live_hr_stream.dart';
import 'package:heliolytics/app/data/services/strap/modules/strap_battery_module.dart';
import 'package:heliolytics/app/data/services/strap/probe/probe_entry.dart';

/// Answers each send on [answers] with the scripted reply (none: silence) and
/// keeps what was sent.
class _Link extends BandLink {
  _Link() : super((_) {}, now: () => DateTime.utc(2026, 12, 13, 8));

  final answers = <int, Uint8List>{};
  final sent = <({int endpoint, List<int> payload})>[];
  bool failSend = false;

  @override
  Future<Uint8List?> awaitEndpointPayload(
    int endpoint, {
    Duration timeout = const Duration(seconds: 4),
  }) async => answers[endpoint];

  @override
  Future<void> sendEndpointPayload(
    int endpoint,
    List<int> payload, {
    bool encrypt = false,
  }) async {
    if (failSend) throw StateError('send failed');
    sent.add((endpoint: endpoint, payload: payload));
  }
}

Uint8List _bytes(List<int> b) => Uint8List.fromList(b);

StrapEndpointList _listed(List<int> endpoints) => StrapEndpointList.fromReply(
  _bytes([
    0x04,
    endpoints.length,
    0x00,
    for (final e in endpoints) ...[e & 0xff, e >> 8, 0x01],
  ]),
)!;

void main() {
  group('module versions', () {
    test('PAI: `01 00 05` is version 5; the reply goes to the probe', () async {
      final link = _Link()..answers[paiEndpoint] = _bytes([0x01, 0x00, 0x05]);

      expect(await link.moduleVersion(paiEndpoint), 5);

      expect(link.sent.single.payload, [0x00]);
      final probe = link.probeEntries.single;
      expect(probe.kind, ProbeKind.paiVersion);
      expect(probe.endpoint, paiEndpoint);
      expect(probe.bytes, [0x01, 0x00, 0x05]);
    });

    test('sleep: `02 03 01 ...` is version 3 from byte 1', () async {
      final link = _Link()
        ..answers[sleepEndpoint] = _bytes([0x02, 0x03, 0x01, 0x31, 0x00]);

      expect(await link.moduleVersion(sleepEndpoint), 3);

      expect(link.sent.single.payload, [0x01]);
      expect(link.probeEntries.single.kind, ProbeKind.sleepVersion);
    });

    test('a version is read once per connection', () async {
      final link = _Link()..answers[paiEndpoint] = _bytes([0x01, 0x00, 0x05]);

      await link.moduleVersion(paiEndpoint);
      await link.moduleVersion(paiEndpoint);

      expect(link.sent, hasLength(1));
    });

    test(
      'no reply is version 0, kept as an empty probe, and not cached',
      () async {
        final link = _Link();

        expect(await link.moduleVersion(paiEndpoint), 0);
        link.answers[paiEndpoint] = _bytes([0x01, 0x00, 0x05]);

        expect(link.probeEntries.single.bytes, isEmpty);
        expect(await link.moduleVersion(paiEndpoint), 5);
      },
    );

    test('a failed send is version 0', () async {
      final link = _Link()..failSend = true;

      expect(await link.moduleVersion(sleepEndpoint), 0);
      expect(link.probeEntries.single.bytes, isEmpty);
    });

    test(
      'an endpoint the list leaves out is version 0 and is not asked',
      () async {
        final link = _Link()
          ..endpointList = _listed([0x0028])
          ..answers[paiEndpoint] = _bytes([0x01, 0x00, 0x05]);

        expect(await link.moduleVersion(paiEndpoint), 0);
        expect(link.sent, isEmpty);
      },
    );

    test('an unreadable reply is version 0', () async {
      final link = _Link()..answers[paiEndpoint] = _bytes([0x09, 0x00]);

      expect(await link.moduleVersion(paiEndpoint), 0);
    });
  });

  group('channel job', () {
    final since = DateTime.fromMillisecondsSinceEpoch(
      0x6a378518 * 1000,
      isUtc: true,
    );

    test(
      'sends `0c since u32` and returns the reply with its header',
      () async {
        final reply = _bytes([0x0d, 0x00, 0x01, 1, 2, 3]);
        final link = _Link()..answers[paiEndpoint] = reply;

        final result = await link.runChannelJob(paiEndpoint, paiJobOp, since);

        expect(link.sent.single.payload, [0x0c, 0x18, 0x85, 0x37, 0x6a]);
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.reply, reply);
      },
    );

    test('no reply is timedOut', () async {
      final link = _Link();

      final result = await link.runChannelJob(paiEndpoint, paiJobOp, since);

      expect(result.outcome, TypeFetchOutcome.timedOut);
      expect(result.reply, isEmpty);
    });

    test('a reply that is not `0d` is malformed', () async {
      final link = _Link()..answers[paiEndpoint] = _bytes([0x0a, 0x00, 0x01]);

      final result = await link.runChannelJob(paiEndpoint, paiJobOp, since);

      expect(result.outcome, TypeFetchOutcome.malformed);
    });

    test('a failed send ends the job without a reply', () async {
      final link = _Link()..failSend = true;

      final result = await link.runChannelJob(paiEndpoint, paiJobOp, since);

      expect(result.outcome, isNot(TypeFetchOutcome.complete));
      expect(result.reply, isEmpty);
    });
  });

  group('pushed types', () {
    final production = productionRecordTypes
        .map((type) => type.code)
        .where((code) => code != 0x06)
        .toList();

    for (final code in production) {
      final name = strapRecordKey(code);
      test('`11 ${code.toRadixString(16)}` queues $name on 0x004b and on '
          'control 0004', () {
        final onEndpoint = _Link()
          ..handleEndpointPayload(historyVersionEndpoint, _bytes([0x11, code]));
        final onControl = _Link()..onControlValue(_bytes([0x11, code]));

        expect(onEndpoint.takePushedTypes(), [code]);
        expect(onControl.takePushedTypes(), [code]);
      });
    }

    test('a push for the workout detail type queues the summary type', () {
      final link = _Link()..onControlValue(_bytes([0x11, 0x06]));

      expect(link.takePushedTypes(), [0x05]);
    });

    test('two pushes for one type queue it once; take empties the queue', () {
      final link = _Link()
        ..onControlValue(_bytes([0x11, 0x46]))
        ..handleEndpointPayload(historyVersionEndpoint, _bytes([0x11, 0x46]))
        ..onControlValue(_bytes([0x11, 0x3a]));

      expect(link.takePushedTypes(), [0x46, 0x3a]);
      expect(link.takePushedTypes(), isEmpty);
    });

    test('a push for a type the strap does not advertise is logged, not '
        'queued', () {
      final logs = <String>[];
      final link = _LoggingLink(logs)
        ..advertisedTypes = StrapAdvertisedTypes.fromReply(
          _bytes([0x10, 0x00, 0x01, 0x01, 0x00, 0x01, 0x00, 0x01, 0x00]),
        );

      link.onControlValue(_bytes([0x11, 0x46]));

      expect(link.takePushedTypes(), isEmpty);
      expect(
        logs.any((l) => l.contains('0x46') && l.contains('not requested')),
        isTrue,
      );
    });

    test('a push for a type outside the plan is logged, not queued', () {
      final logs = <String>[];
      final link = _LoggingLink(logs)..onControlValue(_bytes([0x11, 0x07]));

      expect(link.takePushedTypes(), isEmpty);
      expect(logs.any((l) => l.contains('0x07')), isTrue);
    });

    test('live HR samples skip the per-sample endpoint log', () {
      final logs = <String>[];
      final link = _LoggingLink(logs);
      link.handleEndpointPayload(
        liveHrSampleEndpoint,
        _bytes([0x05, 0x70, 0x00]),
      );

      expect(
        logs.where((line) => line.contains('← endpoint 0x0048')),
        isEmpty,
      );

      link.handleEndpointPayload(strapBatteryEndpoint, _bytes([0x04, 0x50]));

      expect(
        logs.where((line) => line.contains('← endpoint 0x0029')),
        hasLength(1),
      );
    });
  });
}

class _LoggingLink extends BandLink {
  _LoggingLink(List<String> logs) : super(logs.add);
}
