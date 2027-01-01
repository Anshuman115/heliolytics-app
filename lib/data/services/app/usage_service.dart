import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/build_config.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';

/// Tells the maker's Rybbit server how the app is used: the screens opened,
/// how a sync ended, uncaught errors, and the app and Android versions.
///
/// It never gets health values, strap details, the server address or typed
/// text. A screen is its route pattern, such as `/night/:dayKey`, and an error
/// is its type and place in the code: its message could quote any of those.
/// It has its own HTTP client, so the server token cannot go along.
///
/// Nothing is sent from a build without a site ID, or once the user turns it
/// off. An event that cannot be sent is dropped.
class UsageService extends GetxService {
  UsageService({
    required SettingsStore settings,
    required AppVersionService version,
    required Future<String?> Function() androidVersion,
    String siteId = usageSiteId,
    String url = usageUrl,
    DateTime Function()? now,
  }) : _settings = settings,
       _version = version,
       _androidVersion = androidVersion,
       _siteId = siteId,
       _url = url,
       _now = now ?? DateTime.now,
       _shared = RxBool(settings.getBool(sharedKey) ?? true);

  static const String sharedKey = 'usage_shared';
  static const String installIdKey = 'usage_install_id';

  /// Away this long, Rybbit counts a return as a new visit.
  static const Duration visitGap = Duration(minutes: 30);

  static const String _app = 'com.heliolytics.heliolytics';
  static const String _home = '/';

  final SettingsStore _settings;
  final AppVersionService _version;
  final Future<String?> Function() _androidVersion;
  final String _siteId;
  final String _url;
  final DateTime Function() _now;
  final RxBool _shared;
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );

  late final AppLifecycleListener _lifecycle;
  late final Future<String> _userAgent = _readUserAgent();
  final Set<String> _sentErrors = {};
  DateTime? _hiddenAt;
  String? _route;
  String _tab = 'today';
  String? _sentScreen;
  bool _showing = false;

  /// Whether this build can send at all.
  bool get available => _siteId.isNotEmpty;

  /// The user's choice; on until they turn it off.
  RxBool get shared => _shared;

  bool get _sending => available && _shared.value;

  /// The open screen; home is named after its tab.
  String? get _screen => _route == _home ? '/$_tab' : _route;

  @override
  void onInit() {
    super.onInit();
    _lifecycle = AppLifecycleListener(
      onHide: () => _hiddenAt = _now(),
      onShow: _returned,
    );
  }

  @override
  void onClose() {
    _lifecycle.dispose();
    _dio.close();
    super.onClose();
  }

  /// Keeps the choice. Turning it off also deletes the install number, so a
  /// later yes starts as a new phone.
  Future<void> setShared(bool value) async {
    await _settings.setRx(_shared, sharedKey, value);
    if (value) return _show();
    _sentScreen = null;
    await _settings.remove(installIdKey);
  }

  /// The page on top is now [pattern], a route pattern without its values.
  void openScreen(String pattern) {
    _route = pattern;
    _show();
  }

  /// Home now shows [tab].
  void openTab(String tab) {
    _tab = tab;
    if (_route == _home) _show();
  }

  /// A sync ended. One that ran with the app closed is not use of the app.
  void syncEnded(SyncRunOutcome outcome) {
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    final result = switch (outcome) {
      SyncAccepted(:final partial) => partial ? 'partial' : 'done',
      SyncNothingNew() => 'nothing_new',
      SyncFailed(isWaiting: true) => 'waiting',
      SyncFailed() => 'failed',
    };
    unawaited(
      _send({
        'type': 'custom_event',
        'event_name': 'sync',
        'properties': jsonEncode({
          'result': result,
          if (outcome is SyncFailed && !outcome.isWaiting) ...{
            'cause': outcome.cause.name,
            'server': ?outcome.failureType?.name,
          },
        }),
      }),
    );
  }

  /// An error nothing caught. Each place reports once per app start: a broken
  /// layout throws again on every frame.
  void uncaughtError(Object error, StackTrace? stack) {
    final type = error.runtimeType.toString();
    final frames = [
      for (final frame in _codeFrame.allMatches('${stack ?? ''}')) frame[0]!,
    ];
    final own = frames.firstWhereOrNull(
      (frame) => frame.contains('package:heliolytics/'),
    );
    final place = _codePlace.stringMatch(own ?? frames.firstOrNull ?? '');
    final message = place == null ? type : '$type at $place';
    if (!_sending || !_sentErrors.add(message)) return;
    unawaited(
      _send({
        'type': 'error',
        'event_name': type,
        'properties': jsonEncode({
          'message': message,
          'stack': frames.take(12).join('\n'),
        }),
      }),
    );
  }

  /// One stack line that names code. Anything else, such as an error text that
  /// was made part of the trace, is left out.
  static final RegExp _codeFrame = RegExp(
    r'^#\d+ +[\w.<>$ ]+ \((?:package|dart):[\w./:\-]+\)$',
    multiLine: true,
  );
  static final RegExp _codePlace = RegExp(r'(?:package|dart):[\w./:\-]+');

  void _returned() {
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    if (hiddenAt == null || _now().difference(hiddenAt) < visitGap) return;
    _sentScreen = null;
    _show();
  }

  /// Sends the open screen once the navigation in hand is over, so going back
  /// over several pages counts only the last one.
  void _show() {
    if (_showing) return;
    _showing = true;
    scheduleMicrotask(() {
      _showing = false;
      final screen = _screen;
      if (!_sending || screen == null || screen == _sentScreen) return;
      _sentScreen = screen;
      unawaited(_send({'type': 'pageview'}));
    });
  }

  Future<void> _send(Map<String, Object> event) async {
    final screen = _screen;
    final userAgent = await _userAgent;
    if (!_sending) return;
    try {
      await _dio.post<void>(
        _url,
        data: {
          ...event,
          'site_id': _siteId,
          'hostname': _app,
          'pathname': ?screen,
          'anonymous_id': _installId(),
          'tag': _version.version.value,
        },
        options: Options(headers: {'User-Agent': userAgent}),
      );
    } on DioException {
      // Counting use must never get in the way of it.
    }
  }

  /// A random number made on the first send. It says nothing about the phone.
  String _installId() {
    final saved = _settings.getString(installIdKey);
    if (saved != null) return saved;
    final random = Random.secure();
    final id = [
      for (var i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    unawaited(_settings.set(installIdKey, id));
    return id;
  }

  /// Rybbit reads the Android version from here.
  Future<String> _readUserAgent() async =>
      'Heliolytics/${_version.version.value} '
      '(Linux; Android ${await _androidVersion() ?? ''})';
}
