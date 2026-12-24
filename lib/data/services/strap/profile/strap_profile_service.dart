import 'dart:async';

import 'package:get/get.dart';
import 'package:synchronized/synchronized.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/strap/band_link_when_free.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/link/strap_exchange.dart';
import 'package:heliolytics/data/services/strap/profile/strap_profile_message.dart';

/// Sends the owner's birth date, sex, height and weight to the strap when they
/// differ from what that strap last accepted.
class StrapProfileService extends GetxService {
  StrapProfileService({
    required BandSessionService band,
    required ProfileService profile,
    required SettingsStore store,
  }) : _band = band,
       _profile = profile,
       _store = store {
    _changes = profile.changes.listen((_) => unawaited(_send()));
    _connected = band.snapshot.value.isConnected;
    _link = band.snapshot.listen(_onLink);
    if (_connected) unawaited(_send());
  }

  static const String storageKey = 'strap_profile_sent';

  final BandSessionService _band;
  final ProfileService _profile;
  final SettingsStore _store;
  final Lock _lock = Lock();
  late final StreamSubscription<void> _changes;
  late final StreamSubscription<BandSessionSnapshot> _link;
  late bool _connected;

  void _onLink(BandSessionSnapshot next) {
    final reconnected = next.isConnected && !_connected;
    _connected = next.isConnected;
    if (reconnected) unawaited(_send());
  }

  Future<void> _send() => _lock.synchronized(() async {
    // A profile saved without the strap is sent at the next connect.
    if (!_connected) return;
    try {
      final payload = encodeStrapProfile(await _profile.fetchProfile());
      if (payload == null) return;
      final sent = '${await _band.savedStrapMac()} $payload';
      if (_store.getString(storageKey) == sent) return;
      final reply = await _band.withLinkWhenFree(
        BandSessionOp.strapConfig,
        (link) => strapExchange(
          link,
          strapProfileEndpoint,
          payload,
          isReply: isStrapProfileReply,
        ),
        connect: false,
      );
      final accepted = reply?[1] == 0x01;
      _log('profile ${accepted ? 'accepted' : 'not accepted: $reply'}');
      if (accepted) await _store.set(storageKey, sent);
    } catch (error) {
      _log('profile not sent: $error');
    }
  });

  void _log(String message) =>
      AppLogger.instance.log(message, tag: 'strap-profile');

  @override
  void onClose() {
    unawaited(_changes.cancel());
    unawaited(_link.cancel());
    super.onClose();
  }
}
