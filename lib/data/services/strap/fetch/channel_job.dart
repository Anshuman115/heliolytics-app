import 'dart:typed_data';

/// Request of a channel job: `<op> since u32` (epoch seconds, little endian).
Uint8List encodeChannelRequest(int op, DateTime since) {
  final seconds = since.millisecondsSinceEpoch ~/ 1000;
  return Uint8List.fromList([
    op,
    for (var i = 0; i < 4; i++) (seconds >> (8 * i)) & 0xff,
  ]);
}

/// Reply of a channel job: header `<op+1> status count`, then the records.
class ChannelReply {
  const ChannelReply(this.status, this.raw);

  /// 0 is OK; any other value means the job returned no records.
  final int status;

  /// The whole reply, header included, as uploaded.
  final Uint8List raw;

  static const int headerLength = 3;

  /// The record bytes. The count byte is not used: callers count by length.
  Uint8List get records => Uint8List.sublistView(raw, headerLength);

  bool get hasRecords => status == 0 && raw.length > headerLength;

  /// The newest `u32` time that opens a whole record of [recordLength] bytes;
  /// null when the reply has none. Without a length, the records are the equal
  /// parts the count byte names.
  DateTime? latestRecordTime([int? recordLength]) {
    if (!hasRecords) return null;
    final bytes = records;
    final count = raw[2];
    final size =
        recordLength ??
        (count > 0 && bytes.length % count == 0 ? bytes.length ~/ count : 0);
    if (size < 4) return null;
    final data = ByteData.sublistView(bytes);
    var latest = 0;
    for (var at = 0; at + size <= bytes.length; at += size) {
      final seconds = data.getUint32(at, Endian.little);
      if (seconds > latest) latest = seconds;
    }
    return latest == 0
        ? null
        : DateTime.fromMillisecondsSinceEpoch(latest * 1000, isUtc: true);
  }

  /// Null when [reply] is too short or does not answer [op].
  static ChannelReply? parse(Uint8List reply, int op) {
    if (reply.length < headerLength || reply[0] != op + 1) return null;
    return ChannelReply(reply[1], reply);
  }
}
