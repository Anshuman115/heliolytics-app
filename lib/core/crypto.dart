import 'dart:typed_data';
import 'package:pointycastle/export.dart';

// CRC-32 (IEEE, zlib/ISO-HDLC) — used in Huami chunked frame trailer.
final List<int> _crc32Table = _buildCrc32Table();
List<int> _buildCrc32Table() {
  final t = List<int>.filled(256, 0);
  for (var n = 0; n < 256; n++) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
    }
    t[n] = c;
  }
  return t;
}

/// CRC-32 (IEEE, zlib) over `data[0..end)` — used in Huami chunked frame trailer.
int crc32Huami(Uint8List data, [int? end]) {
  end ??= data.length;
  var crc = 0xFFFFFFFF;
  for (var i = 0; i < end; i++) {
    crc = _crc32Table[(crc ^ data[i]) & 0xFF] ^ (crc >>> 8);
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

class CryptoUtils {
  static Uint8List aes128EcbEncrypt(Uint8List input, Uint8List key) =>
      _aes128Ecb(input, key, encrypt: true);

  static Uint8List aes128EcbDecrypt(Uint8List input, Uint8List key) =>
      _aes128Ecb(input, key, encrypt: false);

  static Uint8List _aes128Ecb(
    Uint8List input,
    Uint8List key, {
    required bool encrypt,
  }) {
    if (key.length != 16) {
      throw ArgumentError('AES key must be 16 bytes (got ${key.length}).');
    }
    if (input.isEmpty || input.length % 16 != 0) {
      throw ArgumentError(
        'AES input must be a non-zero multiple of 16 bytes (got ${input.length}).',
      );
    }
    final cipher = ECBBlockCipher(AESEngine())
      ..init(encrypt, KeyParameter(key));
    final out = Uint8List(input.length);
    for (var off = 0; off < input.length; off += 16) {
      cipher.processBlock(input, off, out, off);
    }
    return out;
  }
}
