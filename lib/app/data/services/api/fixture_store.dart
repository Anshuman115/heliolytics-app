import 'dart:convert';

import 'package:flutter/services.dart';

/// A fixture the app expected to be bundled could not be loaded.
class FixtureMissingError extends Error {
  FixtureMissingError(this.asset, this.reason);

  final String asset;
  final String reason;

  @override
  String toString() => 'FixtureMissingError: $asset ($reason)';
}

/// Loads the bundled JSON fixtures that stand in for routes the server does
/// not serve yet.
class FixtureStore {
  FixtureStore({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const String routeDir = 'assets/fixtures/routes';
  static const String capabilityDir = 'assets/fixtures/capabilities';

  final AssetBundle _bundle;

  Future<Map<String, dynamic>> route(String name) =>
      _load('$routeDir/$name.json');

  Future<Map<String, dynamic>> capability(String name) =>
      _load('$capabilityDir/$name.json');

  Future<Map<String, dynamic>> _load(String asset) async {
    final String raw;
    try {
      raw = await _bundle.loadString(asset);
    } catch (_) {
      throw FixtureMissingError(asset, 'not bundled');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw FixtureMissingError(asset, 'not a JSON object');
    }
    if (decoded is! Map) {
      throw FixtureMissingError(asset, 'not a JSON object');
    }
    return Map<String, dynamic>.from(decoded);
  }
}
