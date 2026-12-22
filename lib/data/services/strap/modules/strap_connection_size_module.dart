import 'dart:typed_data';

const int strapConnectionSizeEndpoint = 0x0015;
const List<int> strapConnectionSizeRequest = <int>[0x01];
const List<int> strapConnectionSizePong = <int>[0x04];
const int minAttMtu = 23;
const int maxAttMtu = 247;

/// True when the strap sent a connection-size ping (`03`) on 0x0015.
bool isConnectionSizePing(Uint8List payload) =>
    payload.isNotEmpty && payload[0] == 0x03;

/// Decodes `02 <n u16 LE>` on endpoint 0x0015 when `23 <= n + 3 <= 247`.
int? parseConnectionPayloadSize(Uint8List payload) {
  if (payload.length < 3 || payload[0] != 0x02) return null;
  final size = payload[1] | (payload[2] << 8);
  final mtu = size + 3;
  if (mtu < minAttMtu || mtu > maxAttMtu) return null;
  return size;
}
