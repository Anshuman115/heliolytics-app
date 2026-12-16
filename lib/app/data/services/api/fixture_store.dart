import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';

/// A capability fixture was requested by a build that must not serve fixtures.
class CapabilityUnavailable implements Exception {
  const CapabilityUnavailable(this.name);

  final String name;

  @override
  String toString() => 'CapabilityUnavailable: $name';
}

/// The capability fixture [name] from [store], or [CapabilityUnavailable] when
/// fixtures are not allowed in this build. Route and capability fixtures exist
/// only in debug builds and tests.
Future<Map<String, dynamic>> gatedCapability(
  FixtureStore store,
  String name, {
  bool allowed = kDebugMode,
}) async {
  if (!allowed) throw CapabilityUnavailable(name);
  return store.capability(name);
}

/// A fixture the app expected to be bundled could not be loaded.
class FixtureMissingError extends Error {
  FixtureMissingError(this.asset, this.reason);

  final String asset;
  final String reason;

  @override
  String toString() => 'FixtureMissingError: $asset ($reason)';
}

/// Loads the bundled JSON fixtures that stand in for routes the server does
/// not serve yet. Routes the server now serves live in `assets/fixtures/live/`,
/// which is not bundled: going live is
/// `git mv assets/fixtures/routes/x.json assets/fixtures/live/x.json`.
class FixtureStore {
  FixtureStore({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const String routeDir = 'assets/fixtures/routes';
  static const String capabilityDir = 'assets/fixtures/capabilities';
  static const String demoDir = 'assets/fixtures/demo';

  final AssetBundle _bundle;

  Future<Map<String, dynamic>> route(String name) =>
      _load('$routeDir/$name.json');

  Future<Map<String, dynamic>> capability(String name) =>
      _load('$capabilityDir/$name.json');

  /// Demo data for [name], with its day tokens resolved against today (see
  /// [resolveDemoTokens]).
  Future<Map<String, dynamic>> demo(String name, {DateTime? now}) => _load(
    '$demoDir/$name.json',
    resolve: (raw) => resolveDemoTokens(raw, now: now),
  );

  Future<Map<String, dynamic>> _load(
    String asset, {
    String Function(String raw)? resolve,
  }) async {
    final String raw;
    try {
      raw = await _bundle.loadString(asset);
    } catch (_) {
      throw FixtureMissingError(asset, 'not bundled');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(resolve == null ? raw : resolve(raw));
    } on FormatException {
      throw FixtureMissingError(asset, 'not a JSON object');
    }
    if (decoded is! Map) {
      throw FixtureMissingError(asset, 'not a JSON object');
    }
    return Map<String, dynamic>.from(decoded);
  }
}

final RegExp _demoInstant = RegExp(r'@T([+-]\d+)@(\d{2}):(\d{2})(?::(\d{2}))?');
final RegExp _demoDay = RegExp(r'@D([+-]\d+)');

/// Demo files are written relative to today in IST so they never go stale:
/// `@D-3` becomes the day key three days ago, and `@T-3@07:10` becomes 07:10
/// IST on that day as a UTC ISO-8601 instant. `@T-3@07:10:30` keeps its
/// seconds, for series finer than a minute.
String resolveDemoTokens(String raw, {DateTime? now}) {
  final today = todayDayKey(now: now);
  return raw
      .replaceAllMapped(_demoInstant, (m) {
        final day = dayKeyToDate(shiftDayKey(today, int.parse(m[1]!)));
        return DateTime.utc(
          day.year,
          day.month,
          day.day,
          int.parse(m[2]!),
          int.parse(m[3]!),
          int.parse(m[4] ?? '0'),
        ).subtract(const Duration(seconds: istOffsetSec)).toIso8601String();
      })
      .replaceAllMapped(_demoDay, (m) => shiftDayKey(today, int.parse(m[1]!)));
}
