import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/app/data/services/strap/strap_health_config_service.dart';

/// Old screens' view of [StrapHealthConfigService] until Riverpod is removed
/// (ticket 105).
class StrapHealthConfigNotifier extends Notifier<StrapHealthConfigState> {
  late StrapHealthConfigService _service;

  @override
  StrapHealthConfigState build() {
    ref.keepAlive();
    _service = ref.read(strapHealthConfigServiceProvider);
    final sub = _service.state.listen((next) => state = next);
    ref.onDispose(sub.cancel);
    return _service.state.value;
  }

  Future<void> load() => _service.load();

  Future<void> setAllDay(bool on) => _service.setAllDay(on);

  Future<void> setLowAlert(int value) => _service.setLowAlert(value);
}

final strapHealthConfigProvider =
    NotifierProvider<StrapHealthConfigNotifier, StrapHealthConfigState>(
      StrapHealthConfigNotifier.new,
    );
