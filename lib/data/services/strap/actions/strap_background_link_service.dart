import 'dart:async';

import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';

const String backgroundLinkChannel = 'com.heliolytics/companion';
const String companionAssociationIdKey = 'companion_association_id';
const String companionDeclinedKey = 'companion_declined';

enum BackgroundLinkState { notLinked, linked, declined, unavailable }

/// How one system prompt ended.
enum BackgroundLinkOutcome { linked, declined, notFound, failed }

/// The background link: Android's companion association with the paired
/// strap. The OS holds the association; [state] is read from it again at
/// start, on resume and after every prompt. When Android reports the strap
/// near, this service only asks the owners of the link to connect.
class StrapBackgroundLinkService extends GetxService {
  StrapBackgroundLinkService({
    required BandSessionService band,
    required BandAlertsService alerts,
    required SettingsStore settings,
  }) : _band = band,
       _alerts = alerts,
       _settings = settings;

  static const MethodChannel _channel = MethodChannel(backgroundLinkChannel);

  final BandSessionService _band;
  final BandAlertsService _alerts;
  final SettingsStore _settings;

  /// Null before the first read.
  final Rxn<BackgroundLinkState> state = Rxn<BackgroundLinkState>();

  static void _log(String message) =>
      AppLogger.instance.log(message, tag: 'background_link');

  /// Takes the calls of the Android side and reads the association.
  void start() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'strapInRange') await onStrapInRange();
    });
    unawaited(refresh());
  }

  /// Reads what the OS holds. A failed read keeps the last [state].
  Future<void> refresh() async {
    try {
      final reply = await _channel.invokeMapMethod<String, Object?>(
        'status',
        await _band.savedStrapMac(),
      );
      final linked = reply?['linked'] == true;
      await _settings.set(companionAssociationIdKey, reply?['id']);
      if (linked) await _settings.remove(companionDeclinedKey);
      _publish(
        reply?['supported'] != true
            ? BackgroundLinkState.unavailable
            : linked
            ? BackgroundLinkState.linked
            : _settings.getBool(companionDeclinedKey) == true
            ? BackgroundLinkState.declined
            : BackgroundLinkState.notLinked,
      );
    } on MissingPluginException {
      _publish(BackgroundLinkState.unavailable);
    } on PlatformException catch (e) {
      _log('association read failed: ${e.message}');
    }
  }

  /// Shows the system prompt for the paired strap.
  Future<BackgroundLinkOutcome> link() async {
    final mac = await _band.savedStrapMac();
    if (mac == null) return BackgroundLinkOutcome.failed;
    final reply = await _channel.invokeMethod<String>('link', mac);
    final outcome =
        BackgroundLinkOutcome.values.asNameMap()[reply] ??
        BackgroundLinkOutcome.failed;
    _log('association prompt: ${outcome.name}');
    if (outcome == BackgroundLinkOutcome.declined) {
      await _settings.set(companionDeclinedKey, true);
    }
    await refresh();
    return outcome;
  }

  /// Removes the association.
  Future<void> unlink() async {
    await _channel.invokeMethod<void>('unlink');
    await refresh();
  }

  /// Removes the association and the remembered answer, for Forget.
  Future<void> forget() async {
    try {
      await _channel.invokeMethod<void>('unlink');
    } on MissingPluginException {
      // Not an Android build; there is nothing associated.
    }
    await _settings.remove(companionAssociationIdKey);
    await _settings.remove(companionDeclinedKey);
    _band.keepLinkedInBackground = false;
    if (state.value != BackgroundLinkState.unavailable) {
      state.value = BackgroundLinkState.notLinked;
    }
  }

  /// Android saw the strap, or started the app without a screen. Band alerts
  /// take the link when they are on; else the session service waits for the
  /// strap, only while the background link is on.
  Future<void> onStrapInRange() async {
    if (await _band.isConnectHeld()) return;
    _log('strap reported near');
    await _alerts.onStrapNear();
    if (_alerts.alerts.value.isForwarding) return;
    if (state.value == null) await refresh();
    if (state.value != BackgroundLinkState.linked) return;
    unawaited(_band.waitForStrap(_log));
  }

  void _publish(BackgroundLinkState next) {
    state.value = next;
    _band.keepLinkedInBackground = next == BackgroundLinkState.linked;
  }
}
