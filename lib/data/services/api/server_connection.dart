import 'dart:async';
import 'dart:convert';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/api/read_requests.dart';
import 'package:heliolytics/data/services/storage/auth_key_store.dart';

enum ServerStatus { none, signedOut, signedIn }

/// The one server this phone uses and the token it signed in with. Every API
/// service holds the same instance, so a new sign-in reaches all of them.
class ServerConnection {
  ServerConnection({
    AuthKeyStore? store,
    Uri? origin,
    String? serverId,
    String? token,
  }) : _store = store,
       _origin = origin,
       _serverId = serverId,
       _token = token,
       status = Rx(_statusOf(origin, token));

  /// The saved connection, or an unconnected one when nothing readable is
  /// saved.
  static Future<ServerConnection> load(AuthKeyStore store) async {
    try {
      final raw = await store.read(storageKey);
      if (raw != null) {
        final saved = jsonDecode(raw) as Map<String, dynamic>;
        return ServerConnection(
          store: store,
          origin: Uri.parse(saved['origin'] as String),
          serverId: saved['serverId'] as String,
          token: saved['token'] as String?,
        );
      }
    } catch (e) {
      AppLogger.instance.log(
        'Saved server connection unreadable',
        tag: 'server',
        error: e,
      );
    }
    return ServerConnection(store: store);
  }

  static const String storageKey = 'server_connection';

  final AuthKeyStore? _store;
  Uri? _origin;
  String? _serverId;
  String? _token;

  /// Fires on every sign-in, also one that replaces another.
  final Rx<ServerStatus> status;

  Uri? get origin => _origin;
  String? get token => _token;

  /// Whose data this is: the server's own ID, so a new address or a new
  /// sign-in keeps saved data and unsent uploads. Empty before the first
  /// sign-in.
  String get account => _serverId ?? '';

  Future<void> signedIn({
    required Uri origin,
    required String serverId,
    required String token,
  }) async {
    await _save(origin, serverId, token);
    _origin = origin;
    _serverId = serverId;
    _token = token;
    ReadRequests.instance.invalidate();
    status.trigger(ServerStatus.signedIn);
  }

  /// The server refused [token]. A late refusal of an older token is ignored.
  void expire(String token) {
    if (token != _token) return;
    _token = null;
    status.value = ServerStatus.signedOut;
    unawaited(
      _save(_origin!, _serverId!, null).catchError(
        (Object e) => AppLogger.instance.log(
          'Signed-out state not saved',
          tag: 'server',
          error: e,
        ),
      ),
    );
  }

  Future<void> _save(Uri origin, String serverId, String? token) async =>
      _store?.write(
        storageKey,
        jsonEncode({
          'origin': origin.toString(),
          'serverId': serverId,
          'token': token,
        }),
      );

  static ServerStatus _statusOf(Uri? origin, String? token) => origin == null
      ? ServerStatus.none
      : token == null
      ? ServerStatus.signedOut
      : ServerStatus.signedIn;
}
