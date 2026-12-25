import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

/// Bytes from a hex string such as `03 01 04`.
Uint8List hexBytes(String text) => Uint8List.fromList([
  for (final byte in text.trim().split(RegExp(r'\s+')))
    int.parse(byte, radix: 16),
]);

String hexOf(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');

/// A strap that keeps alarms in slots and answers endpoint 0x000F like the
/// protocol says, with switches for the replies a real strap can lose.
class FakeAlarmStrap extends BandLink {
  FakeAlarmStrap({
    this.titles = false,
    this.maxCount = 10,
    this.version = 3,
    this.smart = true,
  }) : super((_) {});

  final bool titles;
  final int maxCount;
  final int version;
  final bool smart;

  /// Slot to its record bytes, the title first when titles are on.
  final Map<int, List<int>> records = {};

  /// Every request sent, in order.
  final List<List<int>> requests = [];

  /// Request opcodes whose next reply is lost; the change still lands.
  final List<int> loseReplyTo = [];

  /// Request opcodes the strap answers `01` to but does not apply.
  final Set<int> acceptButIgnore = {};

  /// The status byte the strap answers writes with.
  int writeStatus = 1;

  /// How many list requests, from now, get no reply.
  int silentLists = 0;

  /// How many list requests get no reply once the next write has landed.
  int silentListsAfterNextWrite = 0;

  /// How many capability requests, from now, get no reply.
  int silentCapabilities = 0;

  /// An answer to every request, whatever it was, for malformed tests.
  Uint8List? fixedListReply;

  /// While set, no reply is delivered until it completes.
  Completer<void>? gate;

  Completer<Uint8List?>? _pending;

  /// The requests that were not capability or list reads.
  List<List<int>> get writes => [
    for (final request in requests)
      if (request.first != 0x01 && request.first != 0x09) request,
  ];

  int opcodeCount(int opcode) =>
      requests.where((request) => request.first == opcode).length;

  void put(
    int index, {
    int flags = 0x04,
    int hour = 7,
    int minute = 30,
    int mask = 0x1F,
    String title = '',
  }) {
    records[index] = [
      if (titles) ...[...title.codeUnits, 0],
      flags,
      index,
      hour,
      minute,
      mask & 0xFF,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  @override
  Future<Uint8List?> awaitEndpointPayload(
    int endpoint, {
    Duration timeout = const Duration(seconds: 4),
  }) {
    expectSync(endpoint, 0x000F);
    final pending = Completer<Uint8List?>();
    _pending = pending;
    return pending.future;
  }

  @override
  Future<void> sendEndpointPayload(
    int endpoint,
    List<int> payload, {
    bool encrypt = false,
  }) async {
    expectSync(endpoint, 0x000F);
    expectSync(encrypt, isFalse);
    requests.add(List.of(payload));
    final reply = _respond(payload);
    final pending = _pending;
    final held = gate;
    scheduleMicrotask(() async {
      if (held != null) await held.future;
      pending?.complete(reply);
    });
  }

  Uint8List? _lost(int opcode, List<int> reply) {
    if (loseReplyTo.remove(opcode)) return null;
    return Uint8List.fromList(reply);
  }

  Uint8List? _respond(List<int> payload) {
    final opcode = payload.first;
    final apply = !acceptButIgnore.contains(opcode);
    switch (opcode) {
      case 0x01:
        if (silentCapabilities > 0) {
          silentCapabilities--;
          return null;
        }
        return Uint8List.fromList([
          0x02,
          version,
          maxCount,
          titles ? 1 : 0,
          0,
          smart ? 1 : 0,
        ]);
      case 0x09:
        if (silentLists > 0) {
          silentLists--;
          return null;
        }
        final fixed = fixedListReply;
        if (fixed != null) return fixed;
        final slots = records.keys.toList()..sort();
        return Uint8List.fromList([
          0x0A,
          slots.length,
          for (final slot in slots) ...records[slot]!,
        ]);
      case 0x03:
      case 0x07:
        silentLists = silentListsAfterNextWrite;
        silentListsAfterNextWrite = 0;
        final record = payload.sublist(2);
        final fixedAt = titles ? record.indexOf(0) + 1 : 0;
        if (apply) records[record[fixedAt + 1]] = record;
        return _lost(opcode, [opcode + 1, writeStatus]);
      case 0x05:
        silentLists = silentListsAfterNextWrite;
        silentListsAfterNextWrite = 0;
        if (apply) records.remove(payload[2]);
        return _lost(opcode, [0x06, writeStatus]);
      case 0x0B:
        silentLists = silentListsAfterNextWrite;
        silentListsAfterNextWrite = 0;
        if (apply) records.clear();
        return _lost(opcode, [0x0C, writeStatus]);
    }
    return null;
  }
}

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

/// A band service that leases [link] and counts the leases.
class FakeAlarmBand extends Fake
    with _ServiceLifecycle
    implements BandSessionService {
  FakeAlarmBand(this.link);

  final BandLink link;
  final StreamController<void> push = StreamController<void>.broadcast();
  int leases = 0;
  Object? unavailable;
  int holdsEnded = 0;

  @override
  void endOwnerHold() => holdsEnded++;

  /// The job that holds the strap until [free] is called.
  BandSessionOp? heldBy;
  final Completer<void> _freed = Completer<void>();

  void free() {
    heldBy = null;
    _freed.complete();
  }

  @override
  Future<void> waitWhileHeldBy(
    BandSessionOp op, {
    Duration timeout = const Duration(seconds: 30),
  }) => _freed.future.timeout(timeout, onTimeout: () {});

  @override
  Stream<void> get alarmsChanged => push.stream;

  @override
  Future<T> withLink<T>(
    BandSessionOp op,
    Future<T> Function(BandLink link) body,
  ) async {
    expectSync(op, BandSessionOp.alarms);
    final failure = unavailable;
    if (failure != null) throw failure;
    final holder = heldBy;
    if (holder != null) {
      throw BandUnavailable('Strap busy (${holder.name})', heldBy: holder);
    }
    leases++;
    return body(link);
  }
}

/// A band whose link state the test sets.
class AlarmsBand extends FakeAlarmBand {
  AlarmsBand(super.link, BandSessionSnapshot state)
    : snapshotRx = Rx<BandSessionSnapshot>(state);

  final Rx<BandSessionSnapshot> snapshotRx;

  @override
  Rx<BandSessionSnapshot> get snapshot => snapshotRx;
}
