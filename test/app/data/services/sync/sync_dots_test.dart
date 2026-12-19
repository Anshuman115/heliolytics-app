import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/sync/sync_kinds.dart';

void main() {
  test('16 steps fill a rising prefix of 10 dots, 0 to 10', () {
    var previous = 0;
    for (var k = 0; k <= 16; k++) {
      final filled = syncDotsFor(k, 16);
      expect(filled, inInclusiveRange(previous, syncDotCount));
      expect(filled, k * 10 ~/ 16);
      previous = filled;
    }
    expect(syncDotsFor(16, 16), syncDotCount);
    expect(syncDotsFor(3, 0), 0);
  });

  test('Strap snapshot dots follow the shared rule whatever kind is done', () {
    // Only a late kind is done: dots must still depend on position alone.
    final entries = [
      for (final kind in SyncKind.values)
        SyncKindEntry(
          kind: kind,
          status: kind == SyncKind.values.last
              ? SyncKindStatus.done
              : SyncKindStatus.waiting,
        ),
    ];
    final snapshot = SyncKindsSnapshot(entries, hasRun: true);
    expect(snapshot.dots, syncDotsFor(snapshot.position, snapshot.total));
  });

  test('pulling at 3 of 16 rings dot 1 with only dot 0 filled', () {
    final entries = [
      for (var i = 0; i < SyncKind.values.length; i++)
        SyncKindEntry(
          kind: SyncKind.values[i],
          status: i < 2
              ? SyncKindStatus.done
              : i == 2
              ? SyncKindStatus.pulling
              : SyncKindStatus.waiting,
        ),
    ];
    final snapshot = SyncKindsSnapshot(entries, hasRun: true);
    expect(snapshot.position, 3);
    expect(snapshot.dots, 1);
    expect(snapshot.pullingDot, 1);
  });

  test('nothing pulling or all dots filled rings no dot', () {
    final idle = SyncKindsSnapshot.initial();
    expect(idle.pullingDot, isNull);
    final last = SyncKindsSnapshot([
      for (final kind in SyncKind.values)
        SyncKindEntry(
          kind: kind,
          status: kind == SyncKind.values.last
              ? SyncKindStatus.pulling
              : SyncKindStatus.done,
        ),
    ], hasRun: true);
    expect(last.dots, syncDotCount);
    expect(last.pullingDot, isNull);
  });
}
