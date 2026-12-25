import 'dart:typed_data';

import 'package:heliolytics/data/services/strap/health_config/strap_health_constants.dart';

/// Value types of the versioned settings protocol (Reference §4.1).
const int _typeShort = 0x01;
const int _typeShortList = 0x02;
const int _typeInt = 0x03;
const int _typeByteList = 0x11;
const int _typeString = 0x20;
const int _typeStringEnum = 0x21;
const int _typeHourMinute = 0x30;
const int _typeLong = 0x40;
const int _typeUnboundedInt = 0x50;

class StrapSettingEntry {
  const StrapSettingEntry({
    required this.key,
    required this.type,
    required this.value,
    this.options,
    this.disabled,
    this.hidden,
    this.locked,
  });

  final int key;
  final int type;

  /// The value bytes as sent; a list keeps its count byte.
  final Uint8List value;

  /// The choices of an enum or byte list, or the raw limit bytes of another
  /// type. Null when the message carried none.
  final Uint8List? options;

  final bool? disabled;
  final bool? hidden;
  final bool? locked;

  /// Null for a list, a string or a time of day.
  int? get number => switch (type) {
    strapHealthTypeBool || strapHealthTypeByte => value[0],
    _typeShort => ByteData.sublistView(value).getInt16(0, Endian.little),
    _typeInt ||
    _typeUnboundedInt => ByteData.sublistView(value).getInt32(0, Endian.little),
    _typeLong => ByteData.sublistView(value).getInt64(0, Endian.little),
    _ => null,
  };

  StrapSettingEntry _keepingOptionsOf(StrapSettingEntry? old) =>
      options != null || old?.type != type
      ? this
      : StrapSettingEntry(
          key: key,
          type: type,
          value: value,
          options: old?.options,
          disabled: disabled,
          hidden: hidden,
          locked: locked,
        );
}

/// One `04 01 group version includeOptions count entries` message, a read reply
/// or a push.
class StrapSettingsGroup {
  const StrapSettingsGroup({
    required this.group,
    required this.version,
    required this.entries,
    required this.hasOptions,
    required this.isComplete,
  });

  final int group;
  final int version;
  final List<StrapSettingEntry> entries;
  final bool hasOptions;

  /// Every counted entry was decoded and no byte was left over.
  final bool isComplete;

  StrapSettingEntry? operator [](int key) =>
      entries.where((entry) => entry.key == key).firstOrNull;

  /// [push] applied on top: omitted keys stay and the new version is taken.
  StrapSettingsGroup merge(StrapSettingsGroup push) => StrapSettingsGroup(
    group: group,
    version: push.version,
    hasOptions: hasOptions,
    isComplete: isComplete,
    entries: [
      for (final entry in entries)
        push[entry.key]?._keepingOptionsOf(entry) ?? entry,
      for (final entry in push.entries)
        if (this[entry.key] == null) entry,
    ],
  );
}

/// Null when [payload] is not a successful settings read. The flag bytes after
/// each entry (Reference §4.1) are counted from the length, the group version
/// does not tell them. When no count fits, [protocolVersion] gives it. An entry
/// whose width cannot be told stops the parse and keeps the entries before it.
StrapSettingsGroup? parseSettingsGroup(
  Uint8List payload, {
  int? protocolVersion,
}) {
  if (payload.length < 6 ||
      payload[0] != strapHealthConfigResponse ||
      payload[1] != 0x01) {
    return null;
  }
  for (var flagCount = 0; flagCount <= 3; flagCount++) {
    final read = _parseWithFlags(payload, flagCount);
    if (read.isComplete) return read;
  }
  final flagCount = protocolVersion == null
      ? 0
      : (protocolVersion - 3).clamp(0, 3);
  return _parseWithFlags(payload, flagCount);
}

StrapSettingsGroup _parseWithFlags(Uint8List payload, int flagCount) {
  final hasOptions = payload[4] != 0;
  final count = payload[5];
  final entries = <StrapSettingEntry>[];
  var at = 6;
  while (entries.length < count && at + 2 <= payload.length) {
    final key = payload[at];
    final type = payload[at + 1];
    final valueStart = at + 2;
    final valueEnd = _valueEnd(payload, valueStart, type);
    if (valueEnd == null) break;
    final optionsEnd = hasOptions
        ? _optionsEnd(payload, valueEnd, type)
        : valueEnd;
    if (optionsEnd == null || optionsEnd + flagCount > payload.length) break;
    bool? flag(int index) =>
        index < flagCount ? payload[optionsEnd + index] != 0 : null;
    final counted = type == strapHealthTypeByte || type == _typeByteList;
    entries.add(
      StrapSettingEntry(
        key: key,
        type: type,
        value: Uint8List.sublistView(payload, valueStart, valueEnd),
        options: optionsEnd == valueEnd
            ? null
            : Uint8List.sublistView(
                payload,
                counted ? valueEnd + 1 : valueEnd,
                optionsEnd,
              ),
        disabled: flag(0),
        hidden: flag(1),
        locked: flag(2),
      ),
    );
    at = optionsEnd + flagCount;
  }
  return StrapSettingsGroup(
    group: payload[2],
    version: payload[3],
    entries: entries,
    hasOptions: hasOptions,
    isComplete: entries.length == count && at == payload.length,
  );
}

int? _valueEnd(Uint8List payload, int start, int type) {
  final int end;
  switch (type) {
    case strapHealthTypeBool || strapHealthTypeByte:
      end = start + 1;
    case _typeShort || _typeHourMinute:
      end = start + 2;
    case _typeInt || _typeUnboundedInt:
      end = start + 4;
    case _typeLong:
      end = start + 8;
    case _typeByteList || _typeShortList:
      if (start >= payload.length) return null;
      final width = type == _typeByteList ? 1 : 2;
      end = start + 1 + payload[start] * width;
    case _typeString || _typeStringEnum:
      final terminator = payload.indexOf(0, start);
      if (terminator < 0) return null;
      end = terminator + 1;
    default:
      return null;
  }
  return end <= payload.length ? end : null;
}

int? _optionsEnd(Uint8List payload, int start, int type) {
  final int end;
  switch (type) {
    case strapHealthTypeBool ||
        _typeHourMinute ||
        _typeLong ||
        _typeUnboundedInt:
      end = start;
    case strapHealthTypeByte || _typeByteList:
      if (start >= payload.length) return null;
      end = start + 1 + payload[start];
    case _typeShort:
      end = start + 4;
    case _typeShortList:
      end = start + 6;
    case _typeInt:
      end = start + 8;
    case _typeString:
      end = start + 1;
    case _typeStringEnum:
      return _stringListEnd(payload, start);
    default:
      return null;
  }
  return end <= payload.length ? end : null;
}

/// `maxLength n` and n zero-terminated strings.
int? _stringListEnd(Uint8List payload, int start) {
  if (start + 2 > payload.length) return null;
  var end = start + 2;
  for (var i = 0; i < payload[start + 1]; i++) {
    final terminator = payload.indexOf(0, end);
    if (terminator < 0) return null;
    end = terminator + 1;
  }
  return end;
}

/// A one-byte value to write.
typedef StrapSettingChange = ({int key, int type, int value});

/// `05 group version 00 count entries`, keys ascending.
List<int> encodeSettingsWrite(
  int group,
  int version,
  List<StrapSettingChange> changes,
) => [
  strapHealthConfigSet,
  group,
  version,
  0x00,
  changes.length,
  for (final change in [
    ...changes,
  ]..sort((a, b) => a.key.compareTo(b.key))) ...[
    change.key,
    change.type,
    change.value,
  ],
];
