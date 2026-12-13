import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/capabilities/strap_advertised_types.dart';
import 'package:heliolytics/app/data/services/strap/capabilities/strap_feature_bits.dart';
import 'package:heliolytics/app/data/services/strap/capabilities/strap_type_gate.dart';

/// A feature blob that names group 2 only and sets [setBits] in it.
Uint8List _group2Blob(List<int> setBits) {
  final highest = setBits.fold<int>(0, (a, b) => a > b ? a : b);
  final size = setBits.isEmpty ? 1 : (highest >> 3) + 1;
  final block = List<int>.filled(size, 0);
  for (final index in setBits) {
    block[index >> 3] |= 1 << (index & 7);
  }
  return Uint8List.fromList([0x01, 0x02, size, ...block]);
}

/// A feature blob that names group 1 only.
Uint8List _group1Blob() => Uint8List.fromList([0x01, 0x01, 0x01, 0x00]);

Uint8List _reply(List<int> types) => Uint8List.fromList([
  0x10, 0x00, 0x01, 0x01, 0x00, types.length, 0x00, //
  for (final type in types) ...[type, 0x00],
]);

StrapFeatureBits _bits(Uint8List blob) {
  final bits = StrapFeatureBits.fromBlob(blob);
  expect(bits, isNotNull);
  return bits!;
}

StrapAdvertisedTypes _advertised(List<int> types) {
  final advertised = StrapAdvertisedTypes.fromReply(_reply(types));
  expect(advertised, isNotNull);
  return advertised!;
}

void main() {
  test('no feature bits and no advertised list requests every type', () {
    expect(shouldRequestType(0x01), isTrue);
    expect(shouldRequestType(0x48), isTrue);
    expect(shouldRequestType(0x4C), isTrue);
  });

  test('an advertised list without a type skips that type', () {
    final advertised = _advertised([0x01, 0x48]);

    expect(shouldRequestType(0x4C, advertised: advertised), isFalse);
    expect(shouldRequestType(0x01, advertised: advertised), isTrue);
  });

  test('an advertised list that names 0x48 still skips it when bit 65 is '
      'clear', () {
    final bits = _bits(_group2Blob(const []));
    final advertised = _advertised([0x48]);

    expect(
      shouldRequestType(0x48, bits: bits, advertised: advertised),
      isFalse,
    );
  });

  test('a type with two gate bits needs both of them set', () {
    final bits = _bits(_group2Blob(const [4]));

    expect(shouldRequestType(0x25, bits: bits), isTrue);
    expect(shouldRequestType(0x26, bits: bits), isFalse);
    expect(shouldRequestType(0x27, bits: bits), isFalse);
    expect(
      shouldRequestType(0x27, bits: _bits(_group2Blob(const [4, 21]))),
      isTrue,
    );
  });

  test('0x3B needs bit 50', () {
    expect(
      shouldRequestType(0x3B, bits: _bits(_group2Blob(const []))),
      isFalse,
    );
    expect(
      shouldRequestType(0x3B, bits: _bits(_group2Blob(const [50]))),
      isTrue,
    );
  });

  test('bit 10 set skips 0x3B even when bit 50 is set', () {
    final skip = _bits(_group2Blob(const [skip0x3bBit, 50]));

    expect(shouldRequestType(0x3B, bits: skip), isFalse);
  });

  test('bit 10 clear with bit 50 set requests 0x3B', () {
    final keep = _bits(_group2Blob(const [50]));

    expect(shouldRequestType(0x3B, bits: keep), isTrue);
  });

  test('a blob without group 2 requests gated types', () {
    final bits = _bits(_group1Blob());

    expect(shouldRequestType(0x48, bits: bits), isTrue);
  });

  test('a type outside every table is requested when group 2 is present', () {
    final bits = _bits(_group2Blob(const []));

    expect(shouldRequestType(0x01, bits: bits), isTrue);
  });
}
