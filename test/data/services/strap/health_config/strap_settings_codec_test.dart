import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/strap/health_config/strap_settings_codec.dart';
import 'package:heliolytics/data/services/strap/off_body/settings_read.dart';

StrapSettingsGroup decode(List<int> bytes) =>
    parseSettingsGroup(Uint8List.fromList(bytes))!;

List<int> read(int version, List<List<int>> entries, {bool options = true}) => [
  0x04,
  0x01,
  0x08,
  version,
  options ? 1 : 0,
  entries.length,
  for (final entry in entries) ...entry,
];

void main() {
  test('enum choices and numbers of every width are decoded', () {
    final group = decode(
      read(1, [
        [0x01, 0x10, 0xfe, 0x03, 0x00, 0x01, 0xfe],
        [0x05, 0x01, 0xfe, 0xff, 0x00, 0x00, 0x64, 0x00],
        [0x06, 0x03, 0x01, 0x00, 0x01, 0x00, ...List.filled(8, 0)],
        [0x07, 0x30, 0x16, 0x1e],
        [0x08, 0x40, 0x01, 0, 0, 0, 0, 0, 0, 0],
        [0x04, 0x0b, 0x01],
      ]),
    );

    expect(group.isComplete, isTrue);
    expect(group.version, 1);
    expect(group[0x01]!.number, 0xfe);
    expect(group[0x01]!.options, [0, 1, 0xfe]);
    expect(group[0x05]!.number, -2);
    expect(group[0x06]!.number, 65537);
    expect(group[0x07]!.value, [0x16, 0x1e]);
    expect(group[0x08]!.number, 1);
    expect(group[0x04]!.number, 1);
  });

  for (final flags in [0, 1, 2, 3]) {
    test('$flags flag bytes per entry are told from the length', () {
      final group = decode(
        read(1, [
          [
            0x11,
            0x0b,
            0x01,
            ...[1, 0, 1].take(flags),
          ],
          [
            0x12,
            0x0b,
            0x00,
            ...[0, 1, 0].take(flags),
          ],
        ]),
      );

      expect(group.isComplete, isTrue);
      expect(group[0x12]!.number, 0);
      expect(group[0x11]!.disabled, flags >= 1 ? isTrue : isNull);
      expect(group[0x11]!.hidden, flags >= 2 ? isFalse : isNull);
      expect(group[0x11]!.locked, flags >= 3 ? isTrue : isNull);
    });
  }

  for (final flags in [
    <int>[],
    [0, 0],
  ]) {
    test('a health read at group version 3 with flags $flags', () {
      final group = decode(
        read(3, [
          [0x12, 0x0b, 0x01, ...flags],
          [0x31, 0x0b, 0x00, ...flags],
          [0x32, 0x10, 0x00, 0x04, 0x00, 0x50, 0x55, 0x5a, ...flags],
        ]),
      );

      expect(group.isComplete, isTrue);
      expect(group.entries.map((e) => e.key), [0x12, 0x31, 0x32]);
      expect(group[0x12]!.number, 1);
      expect(group[0x32]!.options, [0, 80, 85, 90]);
    });

    test('an off-body wear read with flags $flags', () {
      final wear = parseSettingsRead(
        Uint8List.fromList([4, 1, 0, 1, 0, 1, 0x10, 0x0b, 1, ...flags]),
      )!;

      expect(wear.bools, {0x10: true});
    });
  }

  test('the protocol version frames a read cut short by an unknown type', () {
    final bytes = Uint8List.fromList(
      read(1, [
        [0x11, 0x0b, 0x01, 0, 0],
        [0x12, 0x0b, 0x01, 0, 0],
        [0x55, 0x99, 0x01, 0, 0],
      ]),
    );

    final group = parseSettingsGroup(bytes, protocolVersion: 5)!;

    expect(group.entries.map((e) => e.key), [0x11, 0x12]);
    expect(group[0x11]!.hidden, isFalse);
    expect(group.isComplete, isFalse);
  });

  test('an unknown type keeps the entries before it', () {
    final group = decode(
      read(1, [
        [0x11, 0x0b, 0x01],
        [0x55, 0x99, 0x01],
        [0x13, 0x0b, 0x01],
      ]),
    );

    expect(group.entries.map((e) => e.key), [0x11]);
    expect(group.isComplete, isFalse);
  });

  test('lists, strings and unbounded numbers do not cut a read short', () {
    final group = decode(
      read(1, [
        [0x40, 0x11, 0x01, 0xdf, 0x02, 0xdf, 0x01],
        [0x06, 0x02, 0x02, 0x64, 0x00, 0x78, 0x00, 1, 2, 0, 0, 0xfa, 0x00],
        [0x50, 0x50, 0x07, 0x00, 0x00, 0x00],
        [0x20, 0x20, 0x41, 0x00, 0x10],
        [0x21, 0x21, 0x42, 0x00, 0x08, 0x02, 0x42, 0x00, 0x43, 0x00],
        [0x11, 0x0b, 0x01],
      ]),
    );

    expect(group.isComplete, isTrue);
    expect(group[0x40]!.value, [0x01, 0xdf]);
    expect(group[0x40]!.options, [0xdf, 0x01]);
    expect(group[0x06]!.value, [0x02, 0x64, 0x00, 0x78, 0x00]);
    expect(group[0x06]!.options, hasLength(6));
    expect(group[0x50]!.number, 7);
    expect(group[0x20]!.options, [0x10]);
    expect(group[0x21]!.value, [0x42, 0x00]);
    expect(group[0x11]!.number, 1);
  });

  test('a message that is not a successful settings read is null', () {
    expect(parseSettingsGroup(Uint8List.fromList([0x06, 0x01])), isNull);
    expect(parseSettingsGroup(Uint8List.fromList([4, 0, 8, 1, 1, 0])), isNull);
  });

  test('a partial push keeps omitted keys, choices and adopts the version', () {
    final group = decode(
      read(1, [
        [0x02, 0x10, 0x96, 0x02, 0x00, 0x96],
        [0x11, 0x0b, 0x01],
      ]),
    );
    final push = decode(
      read(2, options: false, [
        [0x02, 0x10, 0x00],
        [0x13, 0x0b, 0x01],
      ]),
    );

    final merged = group.merge(push);

    expect(merged.version, 2);
    expect(merged[0x02]!.number, 0);
    expect(merged[0x02]!.options, [0, 0x96]);
    expect(merged[0x11]!.number, 1);
    expect(merged[0x13]!.number, 1);
  });

  test('changed keys are written ascending in one message', () {
    expect(
      encodeSettingsWrite(0x08, 1, const [
        (key: 0x03, type: 0x10, value: 0),
        (key: 0x01, type: 0x10, value: 5),
      ]),
      [0x05, 0x08, 0x01, 0x00, 0x02, 0x01, 0x10, 0x05, 0x03, 0x10, 0x00],
    );
  });
}
