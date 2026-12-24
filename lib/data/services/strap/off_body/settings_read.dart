import 'dart:typed_data';

import 'package:heliolytics/data/services/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_settings_codec.dart';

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
  final read = parseSettingsGroup(payload);
  if (read == null) return null;
  return SettingsRead(read.group, read.version, {
    for (final entry in read.entries)
      if (entry.type == strapHealthTypeBool) entry.key: entry.number != 0,
  });
}
