import 'dart:typed_data';

import 'package:heliolytics/data/services/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/health_config/health_config_port.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_settings_codec.dart';

class HealthConfigError implements Exception {
  final String message;
  final bool requiresReconnect;
  final HealthConfigSnapshot? actual;

  const HealthConfigError(
    this.message, {
    this.requiresReconnect = false,
    this.actual,
  });

  @override
  String toString() => message;
}

/// Codec and transaction owner for the encrypted HEALTH endpoint.
class HealthConfigService {
  final void Function(String) log;
  final Duration timeout;

  HealthConfigService({
    required this.log,
    this.timeout = const Duration(seconds: 4),
  });

  Future<HealthConfigSnapshot> setAllDay(
    HealthConfigPort port,
    bool on, {
    required int version,
  }) => _set(
    port,
    key: strapHealthKeyAllDay,
    type: strapHealthTypeBool,
    value: on ? 1 : 0,
    version: version,
    matchesReadback: (actual) => actual.spo2AllDay == on,
    mismatchMessage: 'HEALTH all-day setting did not match readback',
  );

  Future<HealthConfigSnapshot> setLowAlert(
    HealthConfigPort port,
    int value, {
    required int version,
  }) {
    requireStrapHealthLowAlertChoice(value);
    return _set(
      port,
      key: strapHealthKeyLowAlert,
      type: strapHealthTypeByte,
      value: value,
      version: version,
      matchesReadback: (actual) => actual.spo2LowAlert == value,
      mismatchMessage: 'HEALTH low-alert setting did not match readback',
    );
  }

  static HealthConfigSnapshot decodeResponse(Uint8List bytes) {
    final group = parseSettingsGroup(bytes);
    if (group == null ||
        group.group != strapHealthGroup ||
        group.version == 0 ||
        bytes[4] != 0x01) {
      throw const HealthConfigError(
        'Invalid HEALTH response header',
      );
    }
    if (!group.isComplete) {
      throw const HealthConfigError(
        'Unreadable HEALTH response entries',
      );
    }

    final seen = <int>{};
    for (final entry in group.entries) {
      if (!seen.add(entry.key)) {
        throw HealthConfigError(
          'Duplicate HEALTH key ${_hexByte(entry.key)}',
        );
      }
      final expected = _expectedTypes[entry.key];
      if (expected != null && expected != entry.type) {
        throw HealthConfigError(
          'Unexpected HEALTH type ${_hexByte(entry.type)} '
          'for key ${_hexByte(entry.key)}',
        );
      }
      if (entry.type == strapHealthTypeBool && entry.number! > 1) {
        throw const HealthConfigError(
          'Invalid HEALTH BOOL value',
        );
      }
    }

    bool? flag(int key) {
      final value = group[key]?.number;
      return value == null ? null : value == 1;
    }

    return HealthConfigSnapshot(
      version: group.version,
      spo2AllDay: flag(strapHealthKeyAllDay),
      sleepBreathing: flag(strapHealthKeySleepBreathing),
      spo2LowAlert: group[strapHealthKeyLowAlert]?.number,
    );
  }

  static const _expectedTypes = {
    strapHealthKeySleepBreathing: strapHealthTypeBool,
    strapHealthKeyAllDay: strapHealthTypeBool,
    strapHealthKeyLowAlert: strapHealthTypeByte,
  };

  static String _hexByte(int value) =>
      '0x${value.toRadixString(16).padLeft(2, '0')}';

  static String _hex(Uint8List bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');

  static int _decodeAck(Uint8List bytes) {
    if (bytes.length != 2 || bytes[0] != strapHealthConfigAck) {
      throw const HealthConfigError(
        'Malformed HEALTH ACK',
        requiresReconnect: true,
      );
    }
    return bytes[1];
  }

  Future<HealthConfigSnapshot> _set(
    HealthConfigPort port, {
    required int key,
    required int type,
    required int value,
    required int version,
    required bool Function(HealthConfigSnapshot actual) matchesReadback,
    required String mismatchMessage,
  }) async {
    final payload = Uint8List.fromList([
      strapHealthConfigSet,
      strapHealthGroup,
      version,
      0x00,
      0x01,
      key,
      type,
      value,
    ]);
    final ack = await _request(port, payload);
    int ackStatus;
    try {
      ackStatus = _decodeAck(ack);
    } on HealthConfigError {
      await _retire(port);
      rethrow;
    }
    log('HEALTH ACK status=$ackStatus (uninterpreted)');
    final actual = await read(port);
    if (!matchesReadback(actual)) {
      throw HealthConfigError(
        mismatchMessage,
        actual: actual,
      );
    }
    return actual;
  }

  Future<HealthConfigSnapshot> read(HealthConfigPort port) async {
    final response = await _request(
      port,
      Uint8List.fromList([
        strapHealthConfigRequest,
        0x01,
        strapHealthGroup,
        0x03,
        strapHealthKeySleepBreathing,
        strapHealthKeyAllDay,
        strapHealthKeyLowAlert,
      ]),
    );
    // The transaction is complete, so a response we cannot decode leaves the
    // link idle. The settings stay unknown and the sync continues.
    try {
      return decodeResponse(response);
    } on HealthConfigError catch (error) {
      log(
        'HEALTH response rejected: ${error.message}; payload ${_hex(response)}',
      );
      rethrow;
    }
  }

  Future<Uint8List> _request(HealthConfigPort port, Uint8List payload) async {
    final waiter = port.awaitEndpointPayload(
      strapHealthConfigEndpoint,
      timeout: timeout,
    );
    try {
      await port.sendEndpointPayload(
        strapHealthConfigEndpoint,
        payload,
        encrypt: true,
      );
      final response = await waiter;
      if (response == null) {
        throw const HealthConfigError(
          'HEALTH response timed out',
          requiresReconnect: true,
        );
      }
      if (response.isEmpty) {
        throw const HealthConfigError(
          'Strap disconnected during HEALTH transaction',
          requiresReconnect: true,
        );
      }
      return response;
    } catch (error) {
      await _retire(port);
      if (error is HealthConfigError) rethrow;
      throw HealthConfigError(
        'HEALTH request failed: $error',
        requiresReconnect: true,
      );
    }
  }

  Future<void> _retire(HealthConfigPort port) async {
    try {
      await port.retireConfigChannel();
    } catch (e) {
      // Retiring must not hide the failure that made us retire the channel.
      log('HEALTH channel retire failed: $e');
    }
  }
}
