import 'dart:async';
import 'dart:typed_data';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/strap_health_event.dart';
import 'package:heliolytics/data/services/notifications/health_event_notifier.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/health_events/strap_health_event_storage.dart';
import 'package:heliolytics/data/services/strap/modules/strap_health_event_module.dart';

/// Keeps the health alerts the strap pushes and posts a phone note for each.
/// Events only arrive while the strap is [connected], so an empty list for a
/// disconnected time does not mean nothing happened.
class StrapHealthEventService extends GetxService {
  StrapHealthEventService({
    required BandSessionService band,
    required StrapHealthEventStorage storage,
    required HealthEventNotifier notifier,
    DateTime Function()? now,
    void Function(String)? log,
  }) : _band = band,
       _storage = storage,
       _notifier = notifier,
       _now = now ?? DateTime.now,
       _log = log ?? _defaultLog,
       _wasConnected = band.snapshot.value.isConnected {
    _subs.add(band.healthEventPushes.listen(_onPush));
    _subs.add(
      band.snapshot.listen((next) {
        if (next.isConnected == _wasConnected) return;
        _wasConnected = next.isConnected;
        unawaited(_enqueue(_reload));
      }),
    );
    unawaited(_enqueue(_reload));
  }

  final BandSessionService _band;
  final StrapHealthEventStorage _storage;
  final HealthEventNotifier _notifier;
  final DateTime Function() _now;
  final void Function(String) _log;
  final List<StreamSubscription<Object?>> _subs = [];
  final RxList<StrapHealthEvent> _events = <StrapHealthEvent>[].obs;
  bool _wasConnected;
  Future<void> _tail = Future<void>.value();

  /// The saved strap's events, earliest received first. Reactive in `Obx`.
  List<StrapHealthEvent> get events => List.unmodifiable(_events);

  /// Reactive in `Obx`.
  bool get connected => _band.snapshot.value.isConnected;

  /// Forget: removes one strap's events.
  Future<void> forgetStrap(String mac) => _enqueue(() async {
    await _storage.clear(mac);
    _events.clear();
  });

  void _onPush(Uint8List payload) {
    final event = parseStrapHealthEvent(payload, receivedAt: _now());
    if (event == null) {
      _log('health event ignored (${payload.length}B)');
      return;
    }
    unawaited(_enqueue(() => _keep(event)));
  }

  Future<void> _keep(StrapHealthEvent event) async {
    final mac = await _band.savedStrapMac();
    if (mac == null) return;
    final known = await _storage.read(mac);
    final previous = known.firstWhereOrNull(event.sameKey);
    final next = [...known.where((e) => !event.sameKey(e)), event];
    final excess = next.length - StrapHealthEventStorage.maxEvents;
    if (excess > 0) next.removeRange(0, excess);
    await _storage.write(mac, next);
    _events.assignAll(next);
    // A second delivery of the same alert must not ring the phone again.
    if (previous?.value != event.value) await _notifier.show(event);
  }

  Future<void> _reload() async {
    final mac = await _band.savedStrapMac();
    _events.assignAll(mac == null ? const [] : await _storage.read(mac));
  }

  Future<void> _enqueue(Future<void> Function() job) => _tail = _tail
      .then((_) => job())
      .catchError((Object error) => _log('health event failed: $error'));

  @override
  void onClose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    super.onClose();
  }

  static void _defaultLog(String message) =>
      AppLogger.instance.log(message, tag: 'health-events');
}
