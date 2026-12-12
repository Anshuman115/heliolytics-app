import 'package:heliolytics/app/data/services/strap/capabilities/strap_advertised_types.dart';
import 'package:heliolytics/app/data/services/strap/capabilities/strap_feature_bits.dart';
import 'package:heliolytics/app/data/services/strap/capabilities/strap_type_gate.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';

/// Whether [message] is a push `11 <type>`: the strap says new data exists for
/// a history type.
bool isTypePush(List<int> message) => message.length >= 2 && message[0] == 0x11;

/// Types the strap pushed, waiting for the sync to run them. Each type waits
/// once however often it is pushed; a push never runs a fetch by itself.
class PushedTypeQueue {
  final List<int> _queue = [];

  /// Queues the type of push [message]. Returns why it was not queued, or null
  /// when it was. The workout detail type is the pair of the summary type, so
  /// its push queues 0x05.
  String? offer(
    int code, {
    StrapFeatureBits? bits,
    StrapAdvertisedTypes? advertised,
  }) {
    final queued = code == 0x06 ? 0x05 : code;
    final type = strapRecordType(queued);
    final key = strapRecordKey(code);
    if (type == null || !type.isProduction) {
      return 'push for $key: not part of the sync plan, not requested';
    }
    if (!shouldRequestType(queued, bits: bits, advertised: advertised)) {
      return 'push for $key: the strap does not offer it, not requested';
    }
    if (_queue.contains(queued)) return null;
    _queue.add(queued);
    return null;
  }

  /// Takes every queued type in push order and empties the queue.
  List<int> take() {
    final out = List<int>.of(_queue);
    _queue.clear();
    return out;
  }
}
