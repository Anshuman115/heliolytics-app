import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'package:heliolytics/app/data/models/api_key.dart';
import 'package:heliolytics/app/data/models/signed_request.dart';

typedef EpochSecondsFn = int Function();

typedef NonceHexFn = String Function();

/// Builds the authorization headers for one fixed request.
class RequestSigner {
  RequestSigner({EpochSecondsFn? now, NonceHexFn? nonce})
    : _now = now ?? _utcEpochSeconds,
      _nonce = nonce ?? _randomNonceHex;

  static const String authHeaderName = 'X-Heliolytics-Auth';
  static const String contentShaHeaderName = 'X-Heliolytics-Content-SHA256';

  final EpochSecondsFn _now;
  final NonceHexFn _nonce;

  /// Headers for [request]; each call uses a fresh timestamp and nonce.
  Map<String, String> authHeaders({
    required ApiKey key,
    required SignedRequest request,
  }) {
    final ts = _now();
    final nonce = _nonce();
    final canonical = canonicalText(
      kid: key.kid,
      ts: ts,
      nonce: nonce,
      method: request.method,
      escapedPath: request.escapedPath,
      rawQuery: request.rawQuery,
      bodySha256Hex: request.bodySha256Hex,
      contentType: request.contentType,
    );
    final signature = Hmac(
      sha256,
      key.secretBytes,
    ).convert(utf8.encode(canonical)).toString();
    return {
      authHeaderName: '${key.kid}.$ts.$nonce.$signature',
      contentShaHeaderName: request.bodySha256Hex,
    };
  }
}

int _utcEpochSeconds() => DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;

String _randomNonceHex() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// The exact string to sign. It never has an extra trailing newline.
String canonicalText({
  required String kid,
  required int ts,
  required String nonce,
  required String method,
  required String escapedPath,
  required String rawQuery,
  required String bodySha256Hex,
  required String contentType,
}) {
  return <String>[
    kid,
    '$ts',
    nonce,
    method.toUpperCase(),
    escapedPath,
    rawQuery,
    bodySha256Hex.toLowerCase(),
    contentType,
  ].join('\n');
}
