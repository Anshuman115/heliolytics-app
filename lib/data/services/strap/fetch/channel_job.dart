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

  /// Null when [reply] is too short or does not answer [op].
  static ChannelReply? parse(Uint8List reply, int op) {
    if (reply.length < headerLength || reply[0] != op + 1) return null;
    return ChannelReply(reply[1], reply);
  }
}
