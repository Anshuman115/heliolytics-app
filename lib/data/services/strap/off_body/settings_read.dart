import 'dart:typed_data';

/// Wear status: device information group, key 16 (Reference §7.2).
const int wearGroup = 0x00;
const int wearKey = 0x10;

/// Wear-status alert switch: General group, key 44.
const int generalGroup = 0x0a;
const int wearSwitchKey = 0x2c;

/// `03 includeOptions group keyCount key`.
List<int> settingsQuery(int group, int key) => [0x03, 0x00, group, 0x01, key];

/// `05 group groupVersion 00 count key 0B value`.
List<int> settingsBoolWrite(int group, int version, int key, bool value) => [
  0x05,
  group,
  version,
  0x00,
  0x01,
  key,
  0x0b,
  value ? 1 : 0,
];

/// The boolean entries of one `04 01 group version includeOptions count ...`
/// settings message, a reply or a push (Reference §4.1).
class SettingsRead {
  const SettingsRead(this.group, this.version, this.bools);

  final int group;
  final int version;
  final Map<int, bool> bools;
}

/// Decodes [payload]; null when it is not a settings read. A value type whose
/// width is unknown stops the parse, keeping the entries decoded so far.
SettingsRead? parseSettingsRead(Uint8List payload) {
  if (payload.length < 6 || payload[0] != 0x04 || payload[1] != 0x01) {
    return null;
  }
  final version = payload[3];
  final options = payload[4] != 0;
  final flags = version < 4 ? 0 : (version - 3).clamp(1, 3);
  final bools = <int, bool>{};
  var at = 6;
  for (var i = 0; i < payload[5]; i++) {
    if (at + 2 > payload.length) break;
    final key = payload[at];
    final type = payload[at + 1];
    at += 2;
    final int valueLength;
    var extra = 0;
    switch (type) {
      case 0x0b:
        valueLength = 1;
      case 0x10:
        valueLength = 1;
        if (options && at + 1 < payload.length) extra = 1 + payload[at + 1];
      case 0x01:
        valueLength = 2;
        if (options) extra = 4;
      case 0x03:
        valueLength = 4;
        if (options) extra = 8;
      case 0x30:
        valueLength = 2;
      case 0x40:
        valueLength = 8;
      default:
        return SettingsRead(payload[2], version, bools);
    }
    if (at + valueLength + extra + flags > payload.length) break;
    if (type == 0x0b) bools[key] = payload[at] != 0;
    at += valueLength + extra + flags;
  }
  return SettingsRead(payload[2], version, bools);
}
