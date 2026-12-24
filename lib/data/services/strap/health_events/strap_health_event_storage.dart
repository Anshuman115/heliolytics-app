import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/strap_health_event.dart';

const String strapHealthEventBoxName = 'strap_health_event_box';

/// Health alert events in a Hive box, one entry per strap. A disk failure is
/// logged and never thrown.
class StrapHealthEventStorage {
  StrapHealthEventStorage({Box<String>? box}) : _boxOverride = box;

  /// Events kept per strap; the earliest received go first.
  static const int maxEvents = 200;

  final Box<String>? _boxOverride;

  Future<Box<String>> _box() async =>
      _boxOverride ?? await Hive.openBox<String>(strapHealthEventBoxName);

  Future<List<StrapHealthEvent>> read(String mac) async {
    try {
      final raw = (await _box()).get(mac);
      if (raw == null) return const [];
      return [
        for (final entry in jsonDecode(raw) as List)
          ?StrapHealthEvent.fromJson(entry),
      ];
    } catch (error) {
      _log('read failed', error);
      return const [];
    }
  }

  Future<void> write(String mac, List<StrapHealthEvent> events) async {
    try {
      await (await _box()).put(
        mac,
        jsonEncode([for (final event in events) event.toJson()]),
      );
    } catch (error) {
      _log('write failed', error);
    }
  }

  Future<void> clear(String mac) async {
    try {
      await (await _box()).delete(mac);
    } catch (error) {
      _log('clear failed', error);
    }
  }

  void _log(String message, Object error) => AppLogger.instance.log(
    'Health events $message',
    tag: 'health-events',
    error: error,
  );
}
