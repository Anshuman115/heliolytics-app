import 'dart:typed_data';

/// Endpoint of the strap's own service list; request `03` on it, unencrypted.
const int strapEndpointListEndpoint = 0x0000;
const int strapEndpointListRequest = 0x03;

/// One line of the reply: a service id and a flag byte.
class StrapEndpointEntry {
  const StrapEndpointEntry({required this.endpoint, required this.flag});

  final int endpoint;

  /// Meaning not established; kept as the raw byte.
  final int flag;
}

/// The service list the strap reports for this connection.
///
/// Reply layout, read from the June capture: byte 0 is `04`, byte 1 is the
/// entry count, byte 2 is not established, then one 3-byte entry per service:
/// endpoint u16 little endian and a flag byte whose meaning is not
/// established. The capture holds 28 entries in 87 bytes.
class StrapEndpointList {
  StrapEndpointList._(this.entries, this.raw)
    : _endpoints = {for (final entry in entries) entry.endpoint};

  final List<StrapEndpointEntry> entries;

  /// The reply exactly as received, for the probe upload.
  final Uint8List raw;

  final Set<int> _endpoints;

  /// Whether the strap named [endpoint]. A list that was not read decides
  /// nothing; see [endpointListAllows].
  bool isListed(int endpoint) => _endpoints.contains(endpoint);

  /// Parses one reply. Null when the reply is too short for its count or does
  /// not start with `04`, so a caller never gates on a reply it did not
  /// understand. Bytes after the last entry are kept in [raw] and ignored.
  static StrapEndpointList? fromReply(Uint8List reply) {
    if (reply.length < 3 || reply[0] != 0x04) return null;
    final count = reply[1];
    if (reply.length < 3 + count * 3) return null;
    final entries = <StrapEndpointEntry>[];
    for (var i = 0; i < count; i++) {
      final at = 3 + i * 3;
      entries.add(
        StrapEndpointEntry(
          endpoint: reply[at] | reply[at + 1] << 8,
          flag: reply[at + 2],
        ),
      );
    }
    return StrapEndpointList._(List.unmodifiable(entries), reply);
  }
}

/// Module jobs that run only when the strap's endpoint list names them:
/// connection size `0x0015`, live activity `0x0016`, PAI `0x0022`, feature
/// bits `0x0028`, battery `0x0029`, sleep module `0x0032`, live HR `0x0048`,
/// readiness `0x0049`, history version `0x004b`, sport list `0x004d`, and
/// authorization info `0x0082`.
///
/// Record-type fetches are not decided by the list, so a code outside this
/// set is always asked.
const Set<int> endpointListedJobs = {
  0x0015,
  0x0016,
  0x0022,
  0x0028,
  0x0029,
  0x0032,
  0x0048,
  0x0049,
  0x004b,
  0x004d,
  0x0082,
};

/// Whether [endpoint] may be asked. A list that could not be read decides
/// nothing, so every endpoint counts as listed: a gate skips only on a
/// positive answer.
bool endpointListAllows(StrapEndpointList? list, int endpoint) {
  if (list == null || !endpointListedJobs.contains(endpoint)) return true;
  return list.isListed(endpoint);
}
