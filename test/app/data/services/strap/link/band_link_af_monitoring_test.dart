
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/probe/probe_entry.dart';

/// A link whose heart-rate control point write is scripted.
class _AfLink extends BandLink {
  _AfLink({this.present = true, this.error})
    : super((_) {}, now: () => DateTime.utc(2026, 12, 14, 8));

  final bool present;
  final Object? error;
  final written = <List<int>>[];

  @override
  Future<bool> writeHrControlPoint(List<int> command) async {
    if (error != null) throw error!;
    if (!present) return false;
    written.add(command);
    return true;
  }
}

void main() {
  group('AF monitoring write', () {
    test('on writes `15 03 01` and keeps the bytes as a probe entry', () async {
      final link = _AfLink();

      expect(await link.writeAfMonitoring(true), isTrue);

      expect(link.written.single, [0x15, 0x03, 0x01]);
      final probe = link.probeEntries.single;
      expect(probe.kind, ProbeKind.afMonitoringWrite);
      expect(probe.bytes, [0x15, 0x03, 0x01]);
      expect(probe.receivedAt, DateTime.utc(2026, 12, 14, 8));
    });

    test('off writes `15 03 00`', () async {
      final link = _AfLink();

      expect(await link.writeAfMonitoring(false), isTrue);

      expect(link.written.single, [0x15, 0x03, 0x00]);
    });

    test('a missing characteristic is false and recorded as failed', () async {
      final link = _AfLink(present: false);

      expect(await link.writeAfMonitoring(true), isFalse);

      final probe = link.probeEntries.single;
      expect(probe.kind, ProbeKind.afMonitoringWriteFailed);
      expect(probe.bytes, [0x15, 0x03, 0x01]);
    });

    test('a write that throws is false and recorded as failed', () async {
      final link = _AfLink(error: StateError('gatt'));

      expect(await link.writeAfMonitoring(false), isFalse);

      expect(link.probeEntries.single.kind, ProbeKind.afMonitoringWriteFailed);
      expect(link.probeEntries.single.bytes, [0x15, 0x03, 0x00]);
    });

    test('the real seam without the characteristic is false', () async {
      final link = BandLink((_) {}, now: () => DateTime.utc(2026, 12, 14));

      expect(await link.writeAfMonitoring(true), isFalse);
    });
  });
}
