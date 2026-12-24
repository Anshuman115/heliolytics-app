import 'dart:typed_data';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

String hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');

/// A link that records what is sent and answers through [reply]; a null
/// answer is a timeout.
class ScriptedLink extends BandLink {
  ScriptedLink(this.reply) : super((_) {});

  List<List<int>>? Function(List<int> payload) reply;
  final sent = <String>[];
  List<List<int>> _queued = [];

  @override
  Future<void> sendEndpointPayload(
    int endpoint,
    List<int> payload, {
    bool encrypt = false,
  }) async {
    sent.add(hex(payload));
    _queued = [...?reply(payload)];
  }

  @override
  Future<Uint8List?> awaitEndpointPayload(
    int endpoint, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    await Future<void>.delayed(Duration.zero);
    return _queued.isEmpty ? null : Uint8List.fromList(_queued.removeAt(0));
  }
}

/// A session service whose strap [away] or [heldBy] another operation fails
/// the lease as the real one does.
class ScriptedBand extends Mock implements BandSessionService {
  ScriptedBand(this.link, {bool connected = true})
    : snapshot = Rx(
        BandSessionSnapshot(
          linkState: connected
              ? BandLinkState.connected
              : BandLinkState.disconnected,
        ),
      ),
      away = !connected;

  final ScriptedLink link;
  bool away;
  String mac = 'AA';

  @override
  final Rx<BandSessionSnapshot> snapshot;

  @override
  Future<String?> savedStrapMac() async => mac;

  void drop() {
    away = true;
    snapshot.value = const BandSessionSnapshot();
  }

  void comeBack() {
    away = false;
    snapshot.value = const BandSessionSnapshot(
      linkState: BandLinkState.connected,
    );
  }

  @override
  Future<T> withLink<T>(
    BandSessionOp op,
    Future<T> Function(BandLink link) body,
  ) async {
    if (away) {
      throw const BandUnavailable('away', failure: BandFailure.unreachable);
    }
    return body(link);
  }
}
