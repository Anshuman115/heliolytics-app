import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:get/get.dart' hide Response;

/// App-wide record of a screen showing a saved copy: whether the latest reply
/// came from the phone instead of the server, and when that copy was saved.
///
/// Every GET keeps its last good reply in [store]. That reply is served only
/// when the phone cannot reach the server; a 4xx or 5xx reply is never
/// replaced. Controllers read [offline] to choose their offline state, and
/// views format [savedCopyAt].
class ConnectivityState extends GetxService {
  /// [check] and [changes] read the phone's connection from
  /// `connectivity_plus`; main.dart passes the real ones. Without them the
  /// phone counts as connected and never changes, which keeps tests off the
  /// platform channel.
  ConnectivityState({
    CacheStore? store,
    Future<List<ConnectivityResult>> Function()? check,
    Stream<List<ConnectivityResult>>? changes,
  }) : store = store ?? MemCacheStore(),
       _check = check ?? _assumeConnected,
       _changes = changes ?? const Stream<List<ConnectivityResult>>.empty();

  static Future<List<ConnectivityResult>> _assumeConnected() async => const [
    ConnectivityResult.other,
  ];

  /// Where saved copies live: a Hive box on the phone, memory in tests.
  final CacheStore store;

  final Future<List<ConnectivityResult>> Function() _check;
  final Stream<List<ConnectivityResult>> _changes;

  final RxBool offline = false.obs;
  final Rxn<DateTime> savedCopyAt = Rxn<DateTime>();

  /// True when the phone reports no connection at all. This is true before any
  /// GET has fallen back to a saved copy, which [offline] waits for. A failed
  /// read counts as connected, so a send is still tried.
  Future<bool> hasNoConnection() async {
    try {
      final results = await _check();
      return results.every((result) => result == ConnectivityResult.none);
    } catch (_) {
      return false;
    }
  }

  /// Fires each time the phone reports a connection again after a change.
  Stream<void> get connectionRegained => _changes
      .where((results) => results.any((r) => r != ConnectivityResult.none))
      .map((_) {});

  static const String _accountMarkerKey = '__account__';
  String? _boundAccount;
  Future<void> _binding = Future.value();

  /// Waits until [store] belongs to [account], clearing it when the account it
  /// was last used with, kept in a marker entry beside the copies, differs.
  Future<void> _bind(String account) {
    if (_boundAccount == account) return _binding;
    return _binding = _binding.then((_) async {
      if (_boundAccount == account) return;
      try {
        final marker = await store.get(_accountMarkerKey);
        if (marker?.url != account) {
          await store.clean();
          await store.set(_markerFor(account));
        }
        _boundAccount = account;
      } catch (_) {
        // A disk failure leaves the store unbound; the next call tries again.
      }
    });
  }

  static CacheResponse _markerFor(String account) {
    final now = DateTime.now().toUtc();
    return CacheResponse(
      cacheControl: CacheControl(),
      content: null,
      date: null,
      eTag: null,
      expires: null,
      headers: null,
      key: _accountMarkerKey,
      lastModified: null,
      maxStale: null,
      priority: CachePriority.high,
      requestDate: now,
      statusCode: 200,
      responseDate: now,
      url: account,
    );
  }

  /// Marks that the latest reply is a saved copy written at [savedAt].
  void markSavedCopy(DateTime savedAt) {
    offline.value = true;
    savedCopyAt.value = savedAt;
  }

  /// Marks that the latest reply is the profile kept on the phone, which has no
  /// save time.
  void markPhoneCopy() {
    offline.value = true;
    savedCopyAt.value = null;
  }

  /// Marks that the latest reply came from the server.
  void markNetworkReply() {
    offline.value = false;
    savedCopyAt.value = null;
  }

  /// The interceptors every API [Dio] needs, in the order they must run.
  ///
  /// The cache interceptor comes first: it writes each network reply to
  /// [store] and, when the request cannot reach the server, resolves the
  /// request from it. The network marker comes second: [Interceptor.onResponse]
  /// runs in insertion order, so a reply resolved by the cache interceptor
  /// never reaches the marker, while every reply that did come from the
  /// network reaches it and clears the saved-copy state.
  ///
  /// [account] is the API origin plus key fingerprint the requests belong to.
  /// Saved copies are kept for one account at a time: the first read or write
  /// under another account clears the store, so a rebuilt app with another key
  /// or server never reads an earlier account's copy. Nothing about the account
  /// is sent to the server.
  List<Interceptor> interceptors(String account) => [
    DioCacheInterceptor(
      options: CacheOptions(
        // Always ask the network and keep each good reply; the store is read
        // only when the request could not reach the server.
        policy: CachePolicy.refreshForceCache,
        hitCacheOnNetworkFailure: true,
        store: _SavedCopyStore(store, this, account),
      ),
    ),
    _NetworkReplyInterceptor(this),
  ];
}

/// Keeps only the last good reply and reports each saved copy read back after
/// a network failure.
///
/// The cache policy above never reads the store before the request and never
/// serves a reply for a 4xx or 5xx, so a read here happens only on the
/// network-failure path.
class _SavedCopyStore extends CacheStore {
  _SavedCopyStore(this._inner, this._state, this._account);

  final CacheStore _inner;
  final ConnectivityState _state;
  final String _account;

  @override
  Future<CacheResponse?> get(String key) async {
    await _state._bind(_account);
    final saved = await _inner.get(key);
    if (saved != null) _state.markSavedCopy(saved.responseDate);
    return saved;
  }

  /// A 4xx or 5xx reply is not a good copy, so it must not replace the last
  /// one. The server answering 404 still falls back to the bundled fixture.
  @override
  Future<void> set(CacheResponse response) async {
    final status = response.statusCode;
    if (status < 200 || status >= 300) return;
    await _state._bind(_account);
    await _inner.set(response);
  }

  @override
  Future<bool> exists(String key) => _inner.exists(key);

  @override
  Future<List<CacheResponse>> getFromPath(
    RegExp pathPattern, {
    Map<String, String?>? queryParams,
  }) => _inner.getFromPath(pathPattern, queryParams: queryParams);

  @override
  Future<void> delete(String key, {bool staleOnly = false}) =>
      _inner.delete(key, staleOnly: staleOnly);

  @override
  Future<void> deleteFromPath(
    RegExp pathPattern, {
    Map<String, String?>? queryParams,
  }) => _inner.deleteFromPath(pathPattern, queryParams: queryParams);

  @override
  Future<void> clean({
    CachePriority priorityOrBelow = CachePriority.high,
    bool staleOnly = false,
  }) => _inner.clean(priorityOrBelow: priorityOrBelow, staleOnly: staleOnly);

  @override
  Future<void> close() => _inner.close();
}

/// Clears the saved-copy state on every reply that came from the network.
class _NetworkReplyInterceptor extends Interceptor {
  _NetworkReplyInterceptor(this._state);

  final ConnectivityState _state;

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    _state.markNetworkReply();
    handler.next(response);
  }
}
