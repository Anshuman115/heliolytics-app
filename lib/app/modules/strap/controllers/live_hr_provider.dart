import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_provider.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';

export 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart'
    show LiveHrPhase, LiveHrSample, LiveHrState;

/// Old screens' view of [LiveHrService] until Riverpod is removed
/// (ticket 105).
class LiveHrNotifier extends Notifier<LiveHrState> {
  late LiveHrService _service;

  @override
  LiveHrState build() {
    ref.keepAlive();
    _service = ref.read(liveHrServiceProvider);
    final sub = _service.state.listen((next) => state = next);
    ref.onDispose(sub.cancel);
    return _service.state.value;
  }

  Future<void> startMonitoring() => _service.startMonitoring();

  Future<void> stopMonitoring() => _service.stopMonitoring();
}

final liveHrProvider = NotifierProvider<LiveHrNotifier, LiveHrState>(
  LiveHrNotifier.new,
);
