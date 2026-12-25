import 'dart:typed_data';

import 'package:heliolytics/data/services/strap/band_link_when_free.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

const int strapRestartGroup = 0x0a;
const int strapRestartKey = 0x2d;
const int strapRestartTypeBool = 0x0b;

/// How a restart ended, from the phone's side of the link.
enum StrapRestartOutcome {
  /// The strap answered `06 01`; it restarts and the link will drop.
  accepted,

  /// The strap does not report General key `0x2D`; nothing was written.
  unsupported,

  /// The link closed before the answer; the strap may have restarted.
  disconnected,

  /// The write went out and no answer came; the outcome is unknown.
  noReply,

  /// The strap answered something else, or the write could not be sent.
  failed,
}

/// The strap restart: one write on the General group, key `0x2D`.
///
/// Only a connected strap that reports the key restarts. The write is sent
/// once; a lost answer is never followed by a second write.
class StrapRestartService {
  StrapRestartService({
    required BandSessionService band,
    required this.log,
    this.timeout = const Duration(seconds: 4),
  }) : _band = band;

  final BandSessionService _band;
  final void Function(String) log;
  final Duration timeout;

  /// True when the strap reports key `0x2D`, false when it does not. Throws
  /// when the strap cannot be asked. Never connects a closed link.
  Future<bool> reportsKey() async {
    if (!_band.snapshot.value.isConnected) {
      throw StateError('Strap is not connected');
    }
    return await _band.withLinkWhenFree<int?>(
          BandSessionOp.restart,
          (link) => _queryVersion(link),
          connect: false,
        ) !=
        null;
  }

  /// Asks again for the current group version, then writes the restart once.
  Future<StrapRestartOutcome> restart() async {
    _band.endOwnerHold();
    if (!_band.snapshot.value.isConnected) {
      throw StateError('Strap is not connected');
    }
    return _band.withLinkWhenFree<StrapRestartOutcome>(
      BandSessionOp.restart,
      _restart,
      connect: false,
    );
  }

  Future<StrapRestartOutcome> _restart(BandLink link) async {
    final version = await _queryVersion(link);
    if (version == null) {
      log('• restart key 0x2d not reported: nothing written');
      return StrapRestartOutcome.unsupported;
    }
    final write = [
      strapHealthConfigSet,
      strapRestartGroup,
      version,
      0x00,
      0x01,
      strapRestartKey,
      strapRestartTypeBool,
      0x01,
    ];
    final reply = link.awaitEndpointPayload(
      strapHealthConfigEndpoint,
      timeout: timeout,
    );
    log('→ restart write ${_hex(write)}');
    try {
      await link.sendEndpointPayload(
        strapHealthConfigEndpoint,
        write,
        encrypt: true,
      );
    } catch (error) {
      log('✗ restart write failed: $error');
      return StrapRestartOutcome.failed;
    }
    final bytes = await reply;
    log('← restart reply ${bytes == null ? 'none' : _hex(bytes)}');
    if (bytes == null) return StrapRestartOutcome.noReply;
    if (bytes.isEmpty) return StrapRestartOutcome.disconnected;
    final accepted =
        bytes.length >= 2 && bytes[0] == strapHealthConfigAck && bytes[1] == 1;
    return accepted ? StrapRestartOutcome.accepted : StrapRestartOutcome.failed;
  }

  /// The General group version when the strap reports key `0x2D`, else null.
  Future<int?> _queryVersion(BandLink link) async {
    final query = [
      strapHealthConfigRequest,
      0x00,
      strapRestartGroup,
      0x01,
      strapRestartKey,
    ];
    final reply = link.awaitEndpointPayload(
      strapHealthConfigEndpoint,
      timeout: timeout,
    );
    log('→ restart query ${_hex(query)}');
    await link.sendEndpointPayload(
      strapHealthConfigEndpoint,
      query,
      encrypt: true,
    );
    final bytes = await reply;
    log('← restart query reply ${bytes == null ? 'none' : _hex(bytes)}');
    if (bytes == null || bytes.isEmpty) {
      throw StateError('The strap did not answer the restart query');
    }
    final reported =
        bytes.length > 6 &&
        bytes[0] == strapHealthConfigResponse &&
        bytes[2] == strapRestartGroup &&
        bytes[5] >= 1 &&
        bytes[6] == strapRestartKey;
    return reported ? bytes[3] : null;
  }

  static String _hex(List<int> bytes) => Uint8List.fromList(
    bytes,
  ).map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
}
